// Sources/ADHDKiller/UI/OnboardingView.swift
import SwiftUI

struct OnboardingView: View {
    @Bindable var controller: AppController
    @State private var name = ""

    var body: some View {
        VStack(spacing: 14) {
            Text("🏕️").font(.system(size: 40))
            Text("Found your village").font(.headline)
            Text("It grows when you focus. Name it:")
                .font(.caption).foregroundStyle(.secondary)
            TextField("Village name", text: $name)
                .textFieldStyle(.roundedBorder)
                .onSubmit(found)
            Button("Found Village", action: found)
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.vertical, 10)
    }

    private func found() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        controller.setVillageName(trimmed)
    }
}
