// Sources/Hamlet/UI/Settings/UsageHistoryView.swift
import SwiftUI

struct UsageHistoryView: View {
    let controller: AppController
    // "" is a pre-onAppear sentinel; `day` falls back to today so content
    // renders correctly even before the Picker selection is set.
    @State private var selectedDay: String = ""

    private var day: String { selectedDay.isEmpty ? controller.state.currentDayKey : selectedDay }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Usage History").font(.title2.bold())
                Spacer()
                Picker("Day", selection: $selectedDay) {
                    ForEach(controller.usageDays, id: \.self) { key in
                        Text(key == controller.state.currentDayKey ? "Today (\(key))" : key).tag(key)
                    }
                }
                .frame(maxWidth: 220)
            }
            .padding()

            let rows = controller.state.usage.seconds(on: day)
            if rows.isEmpty {
                ContentUnavailableView("No usage recorded yet",
                                       systemImage: "clock.badge.questionmark",
                                       description: Text("Hamlet records app usage as you work."))
            } else {
                List(rows, id: \.bundleID) { row in
                    HStack {
                        Circle()
                            .fill(color(for: row.bundleID))
                            .frame(width: 9, height: 9)
                        Text(controller.state.usage.appNames[row.bundleID] ?? row.bundleID)
                        Spacer()
                        Text(Format.duration(seconds: row.seconds))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                footer
            }
        }
        .onAppear { selectedDay = controller.state.currentDayKey }
    }

    private var footer: some View {
        let totals = controller.state.usage.dayTotals(on: day, classifier: controller.classifier)
        return HStack(spacing: 18) {
            Label(Format.duration(seconds: totals.focus), systemImage: "circle.fill")
                .foregroundStyle(.green)
            Label(Format.duration(seconds: totals.distracting), systemImage: "circle.fill")
                .foregroundStyle(.red)
            Label(Format.duration(seconds: totals.neutral), systemImage: "circle.fill")
                .foregroundStyle(.gray)
            Spacer()
        }
        .font(.caption)
        .padding()
        .background(.quaternary.opacity(0.5))
    }

    private func color(for bundleID: String) -> Color {
        switch controller.classifier.category(for: bundleID) {
        case .productive: .green
        case .distracting: .red
        case .neutral: .gray
        }
    }
}
