// Sources/Hamlet/UI/Settings/AppsView.swift
import SwiftUI

struct AppsView: View {
    let controller: AppController
    @State private var search = ""

    private var rows: [(bundleID: String, name: String, lifetime: Double)] {
        controller.state.usage.lifetime
            .map { (bundleID: $0.key,
                    name: controller.state.usage.appNames[$0.key] ?? $0.key,
                    lifetime: $0.value) }
            .filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
            .sorted { $0.lifetime != $1.lifetime ? $0.lifetime > $1.lifetime : $0.name < $1.name }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Apps").font(.title2.bold())
                Spacer()
                TextField("Search", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 200)
            }
            .padding()

            if rows.isEmpty {
                ContentUnavailableView("No apps seen yet", systemImage: "square.grid.2x2",
                                       description: Text("Apps appear here once Hamlet sees you use them."))
            } else {
                List(rows, id: \.bundleID) { row in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(row.name)
                            Text(row.bundleID).font(.caption2).foregroundStyle(.tertiary)
                        }
                        Spacer()
                        Text(Format.duration(seconds: row.lifetime))
                            .monospacedDigit().foregroundStyle(.secondary)
                        Picker("", selection: binding(for: row.bundleID)) {
                            Text("✅ Productive").tag(AppCategory.productive)
                            Text("❌ Distracting").tag(AppCategory.distracting)
                            Text("➖ Neutral").tag(AppCategory.neutral)
                        }
                        .labelsHidden()
                        .frame(width: 140)
                    }
                }
            }
        }
    }

    private func binding(for bundleID: String) -> Binding<AppCategory> {
        Binding(
            get: { controller.classifier.category(for: bundleID) },
            set: { controller.setOverride(bundleID, category: $0) }
        )
    }
}
