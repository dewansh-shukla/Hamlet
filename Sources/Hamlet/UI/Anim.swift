// Sources/Hamlet/UI/Anim.swift
import Foundation

enum Anim {
    /// Diagnostic kill-switch: launch with HAMLET_NO_ANIM=1 to disable all
    /// popover animations (used to isolate animation-driven window bugs).
    static let disabled = ProcessInfo.processInfo.environment["HAMLET_NO_ANIM"] != nil
}
