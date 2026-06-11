// Sources/ADHDKiller/UI/PopoverView.swift
import SwiftUI

struct PopoverView: View {
    @Bindable var controller: AppController
    @State private var showHistory = false

    var body: some View {
        Group {
            if controller.state.villageName == nil {
                OnboardingView(controller: controller)
            } else if showHistory {
                HistoryView(state: controller.state, back: { showHistory = false })
            } else {
                mainView
            }
        }
        .frame(width: 320)
        .padding(14)
    }

    private var mainView: some View {
        VStack(spacing: 12) {
            header
            ZStack {
                VillageView(state: controller.state)
                if let building = controller.celebration {
                    CelebrationOverlay(building: building)
                }
            }
            statusPill
            progressSection
            footer
        }
    }

    private var header: some View {
        HStack {
            Text("\(controller.state.villageName ?? "") ").font(.headline)
            Spacer()
            Text("Day \(controller.state.dayNumber)").foregroundStyle(.secondary).font(.caption)
            Text("🔥 \(controller.state.streak)").font(.caption)
        }
    }

    private var statusPill: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(controller.isEarning ? Color.green : Color.gray)
                .frame(width: 8, height: 8)
            Text(controller.isEarning ? "Focused — \(controller.currentAppName)" : controller.currentAppName)
                .font(.caption)
            Spacer()
            Text("\(controller.state.todayFocusMinutes) min today").font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let next = controller.state.nextBuilding {
                let progress = min(1.0, Double(controller.state.totalFocusMinutes) / Double(next.thresholdMinutes))
                ProgressView(value: progress)
                    .tint(.green)
                Text("🏗️ Next: \(next.emoji) \(next.name) at \(formatMinutes(next.thresholdMinutes)) total focus")
                    .font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("🏰 Village complete — legend status").font(.caption2)
            }
        }
    }

    private var footer: some View {
        HStack {
            Menu("🏷️ \(controller.currentAppName)") {
                Text("Classify current app").font(.caption)
                Button("✅ Productive") { controller.classifyCurrentApp(as: .productive) }
                Button("❌ Distracting") { controller.classifyCurrentApp(as: .distracting) }
                Button("➖ Neutral") { controller.classifyCurrentApp(as: .neutral) }
            }
            .menuStyle(.borderlessButton).fixedSize()
            Spacer()
            Button("📊") { showHistory = true }.buttonStyle(.plain)
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain).foregroundStyle(.secondary)
        }
        .font(.caption)
    }

    private func formatMinutes(_ m: Int) -> String {
        m < 60 ? "\(m)m" : (m % 60 == 0 ? "\(m / 60)h" : "\(m / 60)h \(m % 60)m")
    }
}

struct CelebrationOverlay: View {
    let building: Building
    var body: some View {
        VStack(spacing: 6) {
            Text(building.emoji).font(.system(size: 44))
            Text("\(building.name) built!").font(.headline)
        }
        .padding(20)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}
