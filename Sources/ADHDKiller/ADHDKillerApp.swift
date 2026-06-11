// Sources/ADHDKiller/ADHDKillerApp.swift
import SwiftUI

@main
struct ADHDKillerApp: App {
    @State private var controller: AppController

    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
        let c = MainActor.assumeIsolated { AppController() }
        MainActor.assumeIsolated { c.start() }
        _controller = State(initialValue: c)
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(controller: controller)
        } label: {
            // Icon reflects village health: wilted variant during decay (spec §5)
            Text(controller.state.decayStage >= 2
                 ? "🥀\(controller.state.unlockedBuildings.count)"
                 : "🌲\(controller.state.unlockedBuildings.count)")
        }
        .menuBarExtraStyle(.window)
    }
}
