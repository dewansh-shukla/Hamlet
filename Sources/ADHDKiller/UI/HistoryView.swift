// Sources/ADHDKiller/UI/HistoryView.swift
import SwiftUI

struct HistoryView: View {
    let state: GameState
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("← Back", action: back).buttonStyle(.plain).font(.caption)
                Spacer()
                Text("History").font(.headline)
                Spacer()
            }
            if state.history.isEmpty {
                Text("No days recorded yet.").font(.caption).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(state.history.suffix(30).reversed(), id: \.dayKey) { day in
                            HStack {
                                Text(day.dayKey).font(.caption.monospaced())
                                Spacer()
                                Text("\(day.focusMinutes) min")
                                    .font(.caption)
                                    .foregroundStyle(day.focusMinutes >= 60 ? .green : .secondary)
                            }
                        }
                    }
                }
                .frame(maxHeight: 200)
            }
            HStack {
                Text("Total: \(state.totalFocusMinutes / 60)h \(state.totalFocusMinutes % 60)m lifetime focus")
                    .font(.caption2).foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(.vertical, 6)
    }
}
