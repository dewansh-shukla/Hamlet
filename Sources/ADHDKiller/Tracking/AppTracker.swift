// Sources/ADHDKiller/Tracking/AppTracker.swift
import AppKit
import CoreGraphics

struct FrontmostSnapshot {
    let bundleID: String?
    let appName: String?
    let secondsSinceInput: TimeInterval
}

enum AppTracker {
    /// Seconds since last user input across common event types. Permission-free.
    static func secondsSinceLastInput() -> TimeInterval {
        let types: [CGEventType] = [.keyDown, .mouseMoved, .leftMouseDown,
                                    .rightMouseDown, .scrollWheel]
        return types.map {
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0)
        }.min() ?? 0
    }

    static func snapshot() -> FrontmostSnapshot {
        let app = NSWorkspace.shared.frontmostApplication
        return FrontmostSnapshot(
            bundleID: app?.bundleIdentifier,
            appName: app?.localizedName,
            secondsSinceInput: secondsSinceLastInput()
        )
    }
}
