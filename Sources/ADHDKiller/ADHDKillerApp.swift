// Sources/ADHDKiller/ADHDKillerApp.swift
import SwiftUI

@main
struct ADHDKillerApp: App {
    init() {
        // Menu-bar-only app: no Dock icon, no app switcher entry.
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra("ADHD Killer", systemImage: "tree") {
            Text("Hello, village")
                .padding()
        }
        .menuBarExtraStyle(.window)
    }
}
