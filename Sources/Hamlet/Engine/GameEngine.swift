// Sources/Hamlet/Engine/GameEngine.swift
import Foundation

enum AppCategory: String, Codable { case productive, distracting, neutral }

struct Tick {
    let date: Date
    let category: AppCategory
    let secondsSinceInput: TimeInterval
    var bundleID: String? = nil
    var appName: String? = nil
}

enum GameEvent: Equatable {
    case buildingUnlocked(Building)
    case decayChanged(Int)
    case streakChanged(Int)
    case dayRolledOver
}

enum GameEngine {
    static let tickSeconds: Double = 5
    static let usageRetentionDays = 90
    static let inputRecencyWindow: TimeInterval = 180   // 3 min
    static let halfRateFactor = 0.5
    static let streakMinimumMinutes = 60
    static let decayTriggerMinutes = 30
    static let restoreMinutes = 120
    static let maxDecayStage = 3
    static let dayBoundaryHour = 4                      // 4 AM rollover
    static let distractingDominatedMinutes = 60
    static let distractingDominanceRatio = 2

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

        if let id = tick.bundleID {
            s.usage.daily[s.currentDayKey, default: [:]][id, default: 0] += tickSeconds
            s.usage.lifetime[id, default: 0] += tickSeconds
            if let name = tick.appName, !name.isEmpty {
                s.usage.appNames[id] = name
            }
        }

        let after = s.unlockedBuildings
        if after.count > buildingsBefore {
            for b in after[buildingsBefore...] { events.append(.buildingUnlocked(b)) }
        }
        return (s, events)
    }

    private static func rollOverIfNeeded(_ s: inout GameState, tick: Tick, calendar: Calendar, events: inout [GameEvent]) {
        let newKey = dayKey(for: tick.date, calendar: calendar)
        guard newKey != s.currentDayKey else { return }

        let yesterdayFocus = s.todayFocusMinutes
        let yesterdayDistracting = Int(s.distractingSecondsToday / 60)
        s.history.append(DayRecord(dayKey: s.currentDayKey, focusMinutes: yesterdayFocus))

        let missedDays = max(0, gameDaysBetween(s.currentDayKey, newKey, calendar: calendar) - 1)

        // Streak
        let oldStreak = s.streak
        s.streak = (yesterdayFocus >= streakMinimumMinutes && missedDays == 0) ? s.streak + 1 : 0
        if s.streak != oldStreak { events.append(.streakChanged(s.streak)) }

        // Decay
        let oldDecay = s.decayStage
        if yesterdayFocus >= restoreMinutes {
            s.decayStage = 0
        } else if yesterdayFocus < decayTriggerMinutes
            || (yesterdayDistracting >= distractingDominatedMinutes
                && yesterdayDistracting > distractingDominanceRatio * yesterdayFocus) {
            s.decayStage += 1
        }
        s.decayStage = min(maxDecayStage, s.decayStage + missedDays)
        if s.decayStage != oldDecay { events.append(.decayChanged(s.decayStage)) }

        s.earnedSecondsToday = 0
        s.distractingSecondsToday = 0
        s.currentDayKey = newKey
        s.usage.daily = s.usage.daily.filter {
            gameDaysBetween($0.key, newKey, calendar: calendar) <= usageRetentionDays
        }
        events.append(.dayRolledOver)
    }

    private static let dayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private static func gameDaysBetween(_ a: String, _ b: String, calendar: Calendar) -> Int {
        dayKeyFormatter.timeZone = calendar.timeZone
        guard let da = dayKeyFormatter.date(from: a), let db = dayKeyFormatter.date(from: b) else {
            assertionFailure("gameDaysBetween: unparseable day key \(a) or \(b)")
            return 1
        }
        return calendar.dateComponents([.day], from: da, to: db).day ?? 1
    }
}
