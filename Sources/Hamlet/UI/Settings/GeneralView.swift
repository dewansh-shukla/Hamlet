// Sources/Hamlet/UI/Settings/GeneralView.swift
import SwiftUI
import ServiceManagement

struct GeneralView: View {
    let controller: AppController
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var confirmingReset = false

    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in
                        do {
                            if on { try SMAppService.mainApp.register() }
                            else { try SMAppService.mainApp.unregister() }
                            loginError = nil
                        } catch {
                            loginError = error.localizedDescription
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                    Text("Launch at login requires Hamlet to run as an .app bundle.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            Section("Game rules") {
                LabeledContent("Day boundary", value: "4:00 AM")
                LabeledContent("Input recency window", value: "3 minutes")
                LabeledContent("Daily usage retention", value: "90 days")
            }

            Section("Danger zone") {
                Button("Reset village…", role: .destructive) { confirmingReset = true }
                    .confirmationDialog(
                        "Reset \(controller.state.villageName ?? "your village")?",
                        isPresented: $confirmingReset
                    ) {
                        Button("Reset everything", role: .destructive) {
                            controller.resetVillage()
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Deletes all buildings, streaks, usage history, and app overrides. This cannot be undone.")
                    }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("General")
        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
    }
}
