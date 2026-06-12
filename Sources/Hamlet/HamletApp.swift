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
            // Single stable Text observing only rarely-changing properties:
            // any label invalidation dismisses the open popover, so this must
            // NOT read controller.state (reassigned every 5s tick).
            // Icon: new building during celebration, wilted during decay (spec §5).
            Text("\(controller.celebration?.emoji ?? (controller.menuDecayStage >= 2 ? "🥀" : "🌲"))\(controller.menuBuildingCount)")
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
