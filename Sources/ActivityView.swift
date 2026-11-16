import SwiftUI

/// Statistics and the full log of checks: when the background refresh really ran, and when the app checked in the foreground.
struct ActivityView: View {
    @State private var log = CheckLog.shared

    var body: some View {
        List {
            Section("Background refresh") { statsRows(.background) }
            Section("Foreground checks (app open)") { statsRows(.foreground) }
            Section("Check now") { statsRows(.manual) }
            Section("Requests to iOS") {
                let s = log.stats(.scheduled)
                row("Background runs requested", "\(s.runs)")
                row("Ended early by iOS", "\(log.stats(.expired).runs)")
                if let perDay = log.backgroundRunsPerDay() { row("Background runs per day", String(format: "%.1f", perDay)) }
            }
            Section("Log") {
                if log.entries.isEmpty { Text("Nothing recorded yet.").foregroundStyle(.secondary) }
                ForEach(log.entries.prefix(200)) { e in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(Self.title(e.event))  \(e.date.formatted(date: .omitted, time: .standard))").font(.subheadline.bold())
                        Text(e.date.formatted(date: .abbreviated, time: .omitted) + (e.detail.isEmpty ? "" : " · " + e.detail)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Activity")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if !log.entries.isEmpty { ToolbarItem { Button("Clear", role: .destructive) { log.clear() } } } }
    }

    @ViewBuilder private func statsRows(_ event: LogEntry.Event) -> some View {
        let s = log.stats(event)
        row("Runs", "\(s.runs)")
        row("Last", s.last.map { $0.formatted(date: .abbreviated, time: .standard) } ?? "never")
        if let a = s.averageGap { row("Average gap", Self.duration(a)) }
        if let l = s.longestGap { row("Longest gap", Self.duration(l)) }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).foregroundStyle(.secondary) }
    }

    static func title(_ event: LogEntry.Event) -> String {
        switch event {
        case .foreground: "Check (app open)"
        case .background: "Check (background)"
        case .manual: "Check now"
        case .scheduled: "Background run requested"
        case .expired: "Background run cut off"
        case .opened: "App opened"
        case .closed: "App left the screen"
        }
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let s = Int(seconds)
        if s < 90 { return "\(s) s" }
        if s < 5400 { return "\(s / 60) min" }
        return String(format: "%.1f h", Double(s) / 3600)
    }
}
