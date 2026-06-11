// Sources/ADHDKiller/UI/VillageView.swift
import SwiftUI

struct VillageView: View {
    let state: GameState
    var hour: Int = Calendar.current.component(.hour, from: Date())

    var skyGradient: LinearGradient {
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
        let grid = VillageRenderer.grid(for: state, hour: hour)
        VStack(spacing: 6) {
            ForEach(Array(grid.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 10) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        Text(cell == "·" ? " " : cell)
                            .font(.system(size: 22))
                            .frame(width: 30, height: 28)
                    }
                }
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(skyGradient)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .saturation(state.decayStage >= 3 ? 0.4 : 1.0)
    }
}
