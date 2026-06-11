// Sources/Hamlet/UI/Settings/ChartsView.swift
import SwiftUI
import Charts

struct ChartsView: View {
    let controller: AppController
    @State private var window = 30

    private struct DayStat: Identifiable {
        let dayKey: String
        let focusMinutes: Double
        let distractingMinutes: Double
        var id: String { dayKey }
        var shortLabel: String { String(dayKey.suffix(5)) }   // "06-12"
    }

    private var stats: [DayStat] {
        let calendar = Calendar.current
        return (0..<window).compactMap { offset -> DayStat? in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            let key = GameEngine.dayKey(for: date)
            let totals = controller.state.usage.dayTotals(on: key, classifier: controller.classifier)
            return DayStat(dayKey: key,
                           focusMinutes: totals.focus / 60,
                           distractingMinutes: totals.distracting / 60)
        }.reversed()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Trends").font(.title2.bold())
                Spacer()
                Picker("", selection: $window) {
                    Text("30 days").tag(30)
                    Text("90 days").tag(90)
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
            }

            Chart(stats) { day in
                BarMark(x: .value("Day", day.shortLabel),
                        y: .value("Minutes", day.focusMinutes))
                    .foregroundStyle(by: .value("Kind", "Focus"))
                BarMark(x: .value("Day", day.shortLabel),
                        y: .value("Minutes", day.distractingMinutes))
                    .foregroundStyle(by: .value("Kind", "Distracting"))
            }
            .chartForegroundStyleScale(["Focus": Color.green, "Distracting": Color.red])
            .chartXAxis {
                AxisMarks { value in
                    if window == 30 || value.index % 7 == 0 { AxisValueLabel() }
                    AxisGridLine()
                }
            }
        }
        .padding()
    }
}
