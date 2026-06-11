// Sources/Hamlet/UI/Settings/SettingsWindowView.swift
import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable {
    case history = "Usage History"
    case apps = "Apps"
    case charts = "Charts"
    case general = "General"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .history: "clock"
        case .apps: "square.grid.2x2"
        case .charts: "chart.bar"
        case .general: "gearshape"
        }
    }
}

struct SettingsWindowView: View {
    let controller: AppController
    @State private var section: SettingsSection = .history

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $section) { s in
                Label(s.rawValue, systemImage: s.icon).tag(s)
            }
            .navigationSplitViewColumnWidth(180)
        } detail: {
            switch section {
            case .history: UsageHistoryView(controller: controller)
            case .apps: AppsView(controller: controller)
            case .charts: ChartsView(controller: controller)
            case .general: GeneralView(controller: controller)
            }
        }
        .frame(minWidth: 640, minHeight: 420)
    }
}
