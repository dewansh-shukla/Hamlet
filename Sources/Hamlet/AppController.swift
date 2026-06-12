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
    var celebration: Building?          // set when a building unlocks, cleared when popover closes

    // Menu bar label state. MenuBarExtra(.window) dismisses its popover whenever
    // the label view invalidates, so the label must only observe these — which
    // are reassigned ONLY when their value actually changes, never per tick.
    private(set) var menuBuildingCount: Int = 0
    private(set) var menuDecayStage: Int = 0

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
        self.menuBuildingCount = state.unlockedBuildings.count
        self.menuDecayStage = state.decayStage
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

        // Guarded assignments: avoid invalidating the menu bar label on no-op ticks.
        let buildings = state.unlockedBuildings.count
        if menuBuildingCount != buildings { menuBuildingCount = buildings }
        if menuDecayStage != state.decayStage { menuDecayStage = state.decayStage }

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
        menuBuildingCount = 0
        menuDecayStage = 0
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

    /// Called when the popover closes after the user has seen the celebration.
    /// Clearing while the popover is open would rebuild the menu bar label and
    /// dismiss the popover mid-view.
    func clearCelebration() {
        if celebration != nil { celebration = nil }
    }

    func save() {
        try? store.save(PersistedData(state: state, overrides: classifier.overrides))
    }
}
