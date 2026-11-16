import Foundation
import Testing
@testable import EishockeyGameCenter

@MainActor @Suite struct CheckLogTests {
    private func log() -> CheckLog { CheckLog(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)) }
    private func at(_ minutes: Double) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + minutes * 60) }

    @Test func statsPerKindWithGaps() {
        let l = log()
        l.add(.background, at: at(0)); l.add(.foreground, at: at(5)); l.add(.background, at: at(20)); l.add(.background, at: at(80))
        let s = l.stats(.background)
        #expect(s.runs == 3 && s.last == at(80))
        #expect(s.longestGap == 60 * 60 && s.averageGap == 40 * 60)
        #expect(l.stats(.foreground).runs == 1 && l.stats(.foreground).averageGap == nil)
        #expect(l.stats(.manual) == CheckLog.Stats())
    }

    @Test func survivesReloadAndIsCapped() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let l = CheckLog(directory: dir)
        for i in 0..<(CheckLog.maxEntries + 5) { l.add(.foreground, "\(i)", at: at(Double(i))) }
        #expect(l.entries.count == CheckLog.maxEntries && l.entries.first?.detail == "\(CheckLog.maxEntries + 4)")
        #expect(CheckLog(directory: dir).entries.count == CheckLog.maxEntries)
    }

    @Test func checkerWritesOneEntryPerRunWithItsKind() async {
        let l = log()
        let store = WatchStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let checker = SiteChecker(fetch: { _ in "" }, notifier: NullNotifier(), log: l)
        _ = await checker.run(store: store, as: .background)
        #expect(l.entries.map(\.event) == [.background])
    }
}

private struct NullNotifier: ChangeNotifying { func post(_ changes: [Change]) async {} }
