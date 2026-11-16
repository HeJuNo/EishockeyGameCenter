import Foundation
import Observation

/// What happened, when: every check (foreground, background, manual), every background request to iOS and every app open or close.
/// Kept apart from the watch state so it survives a reset and shows how often iOS really grants background time.
struct LogEntry: Codable, Identifiable, Equatable {
    enum Event: String, Codable {
        case foreground, background, manual   // a check ran
        case scheduled                        // the app asked iOS for a background run
        case expired                          // iOS ended a background run early
        case opened, closed                   // the app became active / left the screen
    }
    let id: UUID
    let date: Date
    let event: Event
    let detail: String
}

@MainActor @Observable
final class CheckLog {
    static let shared: CheckLog = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return CheckLog(directory: base.appendingPathComponent("Watch"))
    }()
    static let maxEntries = 1000

    private(set) var entries: [LogEntry] = []   // newest first
    @ObservationIgnored private let file: URL

    init(directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        file = directory.appendingPathComponent("log.json")
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode([LogEntry].self, from: data) { entries = saved }
    }

    func add(_ event: LogEntry.Event, _ detail: String = "", at date: Date = .now) {
        entries.insert(LogEntry(id: UUID(), date: date, event: event, detail: detail), at: 0)
        if entries.count > Self.maxEntries { entries.removeLast(entries.count - Self.maxEntries) }
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func clear() {
        entries = []
        try? FileManager.default.removeItem(at: file)
    }

    // MARK: statistics

    struct Stats: Equatable {
        var runs = 0
        var last: Date?
        var averageGap: TimeInterval?   // between two runs of this kind
        var longestGap: TimeInterval?
    }

    func stats(_ event: LogEntry.Event) -> Stats {
        let dates = entries.filter { $0.event == event }.map(\.date)   // newest first
        var s = Stats(runs: dates.count, last: dates.first)
        let gaps = zip(dates, dates.dropFirst()).map { $0.timeIntervalSince($1) }
        if !gaps.isEmpty { s.averageGap = gaps.reduce(0, +) / Double(gaps.count); s.longestGap = gaps.max() }
        return s
    }

    /// Background runs per day the log has covered (from the oldest entry to now).
    func backgroundRunsPerDay(now: Date = .now) -> Double? {
        guard let first = entries.last?.date else { return nil }
        let days = max(now.timeIntervalSince(first) / 86400, 1.0 / 24)
        return Double(stats(.background).runs) / days
    }
}
