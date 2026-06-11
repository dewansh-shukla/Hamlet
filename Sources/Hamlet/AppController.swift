// Sources/Hamlet/AppController.swift
import AppKit
import Foundation
import Observation

@Observable
@MainActor
final class AppController {
    var state: GameState
    var currentAppName: String = "—"
    var currentBundleID: String?
    var currentCategory: AppCategory = .neutral
    var isEarning: Bool = false
    var celebration: Building?          // set briefly when a building unlocks

    private(set) var classifier: Classifier
    private let store: StateStore
    private var timer: Timer?
    private var ticksSinceSave = 0

    init(store: StateStore = StateStore()) {
        self.store = store
        let persisted = store.load()
        self.state = persisted?.state ?? .initial(dayKey: GameEngine.dayKey(for: Date()))
        self.classifier = (try? Classifier.withBundledDefaults(overrides: persisted?.overrides ?? [:]))
            ?? Classifier(defaults: [:])
    }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: GameEngine.tickSeconds, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick(now: Date()) }
        }
        timer?.tolerance = 1
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.save() }
        }
    }

    func tick(now: Date) {
        let snap = AppTracker.snapshot()
        currentAppName = snap.appName ?? "—"
        currentBundleID = snap.bundleID
        currentCategory = snap.bundleID.map { classifier.category(for: $0) } ?? .neutral

        let tick = Tick(date: now, category: currentCategory,
                        secondsSinceInput: snap.secondsSinceInput,
                        bundleID: snap.bundleID, appName: snap.appName)
        let (next, events) = GameEngine.process(state, tick: tick)
        state = next
        isEarning = currentCategory == .productive

        for event in events {
            if case .buildingUnlocked(let b) = event {
                celebration = b
            }
        }

        ticksSinceSave += 1
        if ticksSinceSave >= 12 || !events.isEmpty {   // every 60s or on any event
            save()
            ticksSinceSave = 0
        }
    }

    func setOverride(_ bundleID: String, category: AppCategory) {
        classifier.setOverride(bundleID, category: category)
        save()
    }

    func classifyCurrentApp(as category: AppCategory) {
        guard let id = currentBundleID else { return }
        setOverride(id, category: category)
    }

    /// Full fresh start: deletes persisted state (incl. backup) and reinitializes.
    func resetVillage() {
        try? store.delete()
        state = .initial(dayKey: GameEngine.dayKey(for: Date()))
        classifier = (try? Classifier.withBundledDefaults()) ?? Classifier(defaults: [:])
        celebration = nil
        save()
    }

    /// Day keys that have usage data, newest first (today injected if absent).
    var usageDays: [String] {
        var keys = Set(state.usage.daily.keys)
        keys.insert(state.currentDayKey)
        return keys.sorted(by: >)
    }

    func setVillageName(_ name: String) {
        state.villageName = name
        save()
    }

    func dismissCelebration(after seconds: Double = 4) {
        let current = celebration
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if self?.celebration == current { self?.celebration = nil }
        }
    }

    func save() {
        try? store.save(PersistedData(state: state, overrides: classifier.overrides))
    }
}
