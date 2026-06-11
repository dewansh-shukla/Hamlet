// Sources/ADHDKiller/Engine/GameEngine.swift
import Foundation

enum AppCategory: String, Codable { case productive, distracting, neutral }

struct Tick {
    let date: Date
    let category: AppCategory
    let secondsSinceInput: TimeInterval
}

enum GameEvent: Equatable {
    case buildingUnlocked(Building)
    case decayChanged(Int)
    case streakChanged(Int)
    case dayRolledOver
}

enum GameEngine {
    static let tickSeconds: Double = 5
    static let inputRecencyWindow: TimeInterval = 180   // 3 min
    static let halfRateFactor = 0.5
    static let streakMinimumMinutes = 60
    static let decayTriggerMinutes = 30
    static let restoreMinutes = 120
    static let maxDecayStage = 3
    static let dayBoundaryHour = 4                      // 4 AM rollover

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let shifted = date.addingTimeInterval(-Double(dayBoundaryHour) * 3600)
        // Day keys must be stable yyyy-MM-dd regardless of the user's calendar setting.
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let c = gregorian.dateComponents([.year, .month, .day], from: shifted)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    static func process(_ state: GameState, tick: Tick, calendar: Calendar = .current) -> (GameState, [GameEvent]) {
        var s = state
        var events: [GameEvent] = []

        rollOverIfNeeded(&s, tick: tick, calendar: calendar, events: &events)

        let buildingsBefore = s.unlockedBuildings.count
        switch tick.category {
        case .productive:
            let rate = tick.secondsSinceInput <= inputRecencyWindow ? 1.0 : halfRateFactor
            s.earnedSecondsToday += tickSeconds * rate
            s.totalEarnedSeconds += tickSeconds * rate
        case .distracting:
            s.distractingSecondsToday += tickSeconds
        case .neutral:
            break
        }

        let after = s.unlockedBuildings
        if after.count > buildingsBefore {
            for b in after[buildingsBefore...] { events.append(.buildingUnlocked(b)) }
        }
        return (s, events)
    }

    private static func rollOverIfNeeded(_ s: inout GameState, tick: Tick, calendar: Calendar, events: inout [GameEvent]) {
        // implemented in Task 4
        _ = (tick, calendar)
        _ = events
    }
}
