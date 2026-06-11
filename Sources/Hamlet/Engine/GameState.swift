// Sources/Hamlet/Engine/GameState.swift
import Foundation

struct DayRecord: Codable, Equatable {
    let dayKey: String      // "yyyy-MM-dd" of game day (4 AM boundary)
    let focusMinutes: Int
}

struct GameState: Codable, Equatable {
    var villageName: String?
    var totalEarnedSeconds: Double
    var earnedSecondsToday: Double
    var distractingSecondsToday: Double
    var streak: Int
    var decayStage: Int          // 0 healthy … 3 max fade
    var currentDayKey: String
    var history: [DayRecord]
    var usage: UsageLog = UsageLog()

    static func initial(dayKey: String) -> GameState {
        GameState(villageName: nil, totalEarnedSeconds: 0, earnedSecondsToday: 0,
                  distractingSecondsToday: 0, streak: 0, decayStage: 0,
                  currentDayKey: dayKey, history: [], usage: UsageLog())
    }

    var totalFocusMinutes: Int { Int(totalEarnedSeconds / 60) }
    var todayFocusMinutes: Int { Int(earnedSecondsToday / 60) }

    var unlockedBuildings: [Building] {
        Buildings.all.prefix { $0.thresholdMinutes <= totalFocusMinutes }.map { $0 }
    }
    var nextBuilding: Building? {
        Buildings.all.first { $0.thresholdMinutes > totalFocusMinutes }
    }
    var dayNumber: Int { history.count + 1 }
}

extension GameState {
    private enum CodingKeys: String, CodingKey {
        case villageName, totalEarnedSeconds, earnedSecondsToday,
             distractingSecondsToday, streak, decayStage, currentDayKey,
             history, usage
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        villageName = try c.decodeIfPresent(String.self, forKey: .villageName)
        totalEarnedSeconds = try c.decode(Double.self, forKey: .totalEarnedSeconds)
        earnedSecondsToday = try c.decode(Double.self, forKey: .earnedSecondsToday)
        distractingSecondsToday = try c.decode(Double.self, forKey: .distractingSecondsToday)
        streak = try c.decode(Int.self, forKey: .streak)
        decayStage = try c.decode(Int.self, forKey: .decayStage)
        currentDayKey = try c.decode(String.self, forKey: .currentDayKey)
        history = try c.decode([DayRecord].self, forKey: .history)
        // v1 files have no usage key — migrate to an empty log.
        usage = try c.decodeIfPresent(UsageLog.self, forKey: .usage) ?? UsageLog()
    }
}
