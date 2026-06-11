// Sources/Hamlet/HamletApp.swift
import SwiftUI

@main
struct HamletApp: App {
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
            // Shows new building briefly when a celebration is active
            if let b = controller.celebration {
                Text("\(b.emoji)\(controller.state.unlockedBuildings.count)")
            } else {
                Text(controller.state.decayStage >= 2
                     ? "🥀\(controller.state.unlockedBuildings.count)"
                     : "🌲\(controller.state.unlockedBuildings.count)")
            }
        }
        .menuBarExtraStyle(.window)

        Window("Village", id: "village") {
            VillageWindowView(controller: controller)
        }
        .defaultSize(width: 800, height: 560)

        Window("Hamlet Settings", id: "settings") {
            SettingsWindowView(controller: controller)
        }
        .defaultSize(width: 720, height: 480)
    }
}
