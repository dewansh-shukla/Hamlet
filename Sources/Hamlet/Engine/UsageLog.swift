// Sources/Hamlet/Engine/UsageLog.swift
import Foundation

/// Per-app usage record. Categories are NOT stored — they are resolved through
/// the Classifier at read time so reclassification applies retroactively.
struct UsageLog: Codable, Equatable {
    var daily: [String: [String: Double]] = [:]   // dayKey → bundleID → seconds
    var appNames: [String: String] = [:]          // bundleID → last-seen display name
    var lifetime: [String: Double] = [:]          // bundleID → total seconds, never pruned

    func seconds(on dayKey: String) -> [(bundleID: String, seconds: Double)] {
        (daily[dayKey] ?? [:])
            .map { (bundleID: $0.key, seconds: $0.value) }
            .sorted { $0.seconds != $1.seconds ? $0.seconds > $1.seconds : $0.bundleID < $1.bundleID }
    }

    func dayTotals(on dayKey: String, classifier: Classifier)
        -> (focus: Double, distracting: Double, neutral: Double) {
        var focus = 0.0, distracting = 0.0, neutral = 0.0
        for (id, secs) in daily[dayKey] ?? [:] {
            switch classifier.category(for: id) {
            case .productive: focus += secs
            case .distracting: distracting += secs
            case .neutral: neutral += secs
            }
        }
        return (focus, distracting, neutral)
    }
}
