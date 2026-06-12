// Sources/Hamlet/UI/PopoverView.swift
import SwiftUI

struct PopoverView: View {
    @Bindable var controller: AppController
    @State private var entered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Group {
            if controller.state.villageName == nil {
                OnboardingView(controller: controller)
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
                .opacity(entered ? 1 : 0).offset(y: entered ? 0 : -6)
            ZStack {
                VillageView(state: controller.state)
                if let building = controller.celebration {
                    CelebrationOverlay(building: building)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: controller.celebration)
            .opacity(entered ? 1 : 0).scaleEffect(entered ? 1 : 0.97)
            statusPill
                .opacity(entered ? 1 : 0).offset(y: entered ? 0 : 6)
            progressSection
                .opacity(entered ? 1 : 0).offset(y: entered ? 0 : 6)
            footer
                .opacity(entered ? 1 : 0)
        }
        .onAppear {
            entered = reduceMotion || Anim.disabled
            guard !reduceMotion, !Anim.disabled else { return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { entered = true }
        }
        .onDisappear {
            entered = reduceMotion || Anim.disabled
            // Celebration was seen; clearing now (popover closed) avoids a
            // label rebuild dismissing an open popover.
            controller.clearCelebration()
        }
    }

    private var header: some View {
        HStack {
            Text("\(controller.state.villageName ?? "") ").font(.headline)
            Spacer()
            Text("Day \(controller.state.dayNumber)").foregroundStyle(.secondary).font(.caption)
            Text("🔥 \(controller.state.streak)")
                .font(.caption)
                .scaleEffect(1.0 + min(0.3, Double(controller.state.streak) * 0.02))
        }
    }

    private var statusPill: some View {
        HStack(spacing: 8) {
            BreathingDot(earning: controller.isEarning)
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
                    .animation(.easeOut(duration: 0.8), value: progress)
                Text("🏗️ Next: \(next.emoji) \(next.name) at \(formatMinutes(next.thresholdMinutes)) total focus")
                    .font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("🏰 Village complete — legend status").font(.caption2)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button {
                openWindow(id: "village")
                NSApp.activate(ignoringOtherApps: true)
            } label: { Label("Village", systemImage: "gamecontroller") }
            .buttonStyle(.plain)

            Button {
                openWindow(id: "settings")
                NSApp.activate(ignoringOtherApps: true)
            } label: { Label("Settings", systemImage: "gearshape") }
            .buttonStyle(.plain)

            Menu("🏷️") {
                Text("Classify \(controller.currentAppName)").font(.caption)
                Button("✅ Productive") { controller.classifyCurrentApp(as: .productive) }
                Button("❌ Distracting") { controller.classifyCurrentApp(as: .distracting) }
                Button("➖ Neutral") { controller.classifyCurrentApp(as: .neutral) }
            }
            .menuStyle(.borderlessButton).fixedSize()

            Spacer()
            Button("Quit") {
                controller.save()
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain).foregroundStyle(.secondary)
        }
        .font(.caption)
    }

    private func formatMinutes(_ m: Int) -> String {
        m < 60 ? "\(m)m" : (m % 60 == 0 ? "\(m / 60)h" : "\(m / 60)h \(m % 60)m")
    }
}

struct BreathingDot: View {
    let earning: Bool
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .fill(earning ? Color.green : Color.gray)
            .frame(width: 8, height: 8)
            .scaleEffect(pulse && earning ? 1.35 : 1.0)
            .opacity(pulse && earning ? 0.7 : 1.0)
            .onAppear {
                guard !reduceMotion, !Anim.disabled else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
    }
}

struct CelebrationOverlay: View {
    let building: Building
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if !reduceMotion && !Anim.disabled {
                ForEach(0..<12, id: \.self) { i in
                    ConfettiParticle(index: i, fired: appeared)
                }
            }
            VStack(spacing: 6) {
                Text(building.emoji).font(.system(size: 44))
                    .scaleEffect(appeared ? 1 : 0.2)
                Text("\(building.name) built!").font(.headline)
            }
            .padding(20)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            .scaleEffect(appeared ? 1 : 0.7)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation((reduceMotion || Anim.disabled) ? .none : .spring(response: 0.45, dampingFraction: 0.55)) {
                appeared = true
            }
        }
    }
}

struct ConfettiParticle: View {
    let index: Int
    let fired: Bool
    private static let emojis = ["🎉", "✨", "⭐️", "🎊"]

    var body: some View {
        let angle = Double(index) / 12 * 2 * .pi
        Text(Self.emojis[index % Self.emojis.count])
            .font(.system(size: 14))
            .offset(x: fired ? cos(angle) * 90 : 0,
                    y: fired ? sin(angle) * 70 : 0)
            .opacity(fired ? 0 : 1)
            .animation(.easeOut(duration: 1.2).delay(Double(index) * 0.03), value: fired)
    }
}
