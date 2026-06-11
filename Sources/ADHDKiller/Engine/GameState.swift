// Sources/ADHDKiller/Engine/GameState.swift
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

    static func initial(dayKey: String) -> GameState {
        GameState(villageName: nil, totalEarnedSeconds: 0, earnedSecondsToday: 0,
                  distractingSecondsToday: 0, streak: 0, decayStage: 0,
                  currentDayKey: dayKey, history: [])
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
