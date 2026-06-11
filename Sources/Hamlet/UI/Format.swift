// Sources/Hamlet/UI/Format.swift
import Foundation

enum Format {
    /// 4980 → "1h 23m"; 59 → "<1m"; 300 → "5m"
    static func duration(seconds: Double) -> String {
        let totalMinutes = Int(seconds / 60)
        if totalMinutes < 1 { return "<1m" }
        let h = totalMinutes / 60, m = totalMinutes % 60
        if h == 0 { return "\(m)m" }
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }
}
