// Sources/Hamlet/UI/VillageView.swift
import SwiftUI

struct VillageView: View {
    let state: GameState
    var hour: Int = Calendar.current.component(.hour, from: Date())
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func skyGradient(hour: Int) -> LinearGradient {
        let colors: [Color]
        switch VillageRenderer.skyPhase(hour: hour) {
        case .dawn:  colors = [Color(red: 0.35, green: 0.25, blue: 0.45), Color(red: 0.95, green: 0.6, blue: 0.4)]
        case .day:   colors = [Color(red: 0.25, green: 0.55, blue: 0.85), Color(red: 0.55, green: 0.78, blue: 0.95)]
        case .dusk:  colors = [Color(red: 0.25, green: 0.15, blue: 0.4), Color(red: 0.9, green: 0.45, blue: 0.3)]
        case .night: colors = [Color(red: 0.05, green: 0.07, blue: 0.18), Color(red: 0.12, green: 0.2, blue: 0.32)]
        }
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        Group {
            if reduceMotion || Anim.disabled {
                villageContent(time: 0, hour: hour)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 20)) { ctx in
                    villageContent(time: ctx.date.timeIntervalSinceReferenceDate,
                                   hour: Calendar.current.component(.hour, from: ctx.date))
                }
            }
        }
        .saturation(state.decayStage >= 3 ? 0.4 : 1.0)
        .animation((reduceMotion || Anim.disabled) ? nil : .easeInOut(duration: 1.5), value: state.decayStage)
    }

    private func villageContent(time: TimeInterval, hour: Int) -> some View {
        let grid = VillageRenderer.grid(for: state, hour: hour)
        return VStack(spacing: 6) {
            ForEach(Array(grid.enumerated()), id: \.offset) { rowIdx, row in
                HStack(spacing: 10) {
                    ForEach(Array(row.enumerated()), id: \.offset) { colIdx, cell in
                        cellView(cell, row: rowIdx, col: colIdx, time: time)
                            .frame(width: 30, height: 28)
                    }
                }
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(skyGradient(hour: hour))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func cellView(_ cell: String, row: Int, col: Int, time: TimeInterval) -> some View {
        let text = Text(cell == "·" ? " " : cell).font(.system(size: 22))
        switch cell {
        case "☁️":
            // Clouds drift slowly back and forth across their cell
            text.offset(x: sin(time / 9 + Double(col)) * 7)
        case "〰️":
            // Water shimmer: gentle phase-offset bob per column
            text.offset(x: sin(time / 1.6 + Double(col) * 1.2) * 2)
                .opacity(0.8 + 0.2 * sin(time / 2 + Double(col)))
        case "☀️", "🌙":
            text.offset(y: sin(time / 6) * 2)
        case "🧑‍🌾":
            // Villager wanders a little
            text.offset(x: sin(time / 4) * 5)
        case "💨":
            text.offset(y: sin(time / 3) * -3)
                .opacity(0.55 + 0.35 * sin(time / 3))
        default:
            text
        }
    }
}
