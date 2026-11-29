import Foundation
import Testing
@testable import EishockeyGameCenter

@MainActor @Suite struct LastPageTests {
    /// After a cold start the app opens the page it was left on, not the start page.
    @Test func lastShownPageIsOpenedOnTheNextLaunch() async throws {
        let defaults = UserDefaults.standard
        let page = URL(string: "https://www.eishockey.at/game-center/ice/spiel/seed-1?saison=2026")!
        defaults.removeObject(forKey: "startURL")   // the DEBUG override the UI tests use
        defaults.removeObject(forKey: WebController.lastURLKey)
        defer { defaults.removeObject(forKey: WebController.lastURLKey) }
        #expect(WebController.initialURL() == PageRules.startURL)

        let controller = WebController()
        controller.webView.loadHTMLString("<p>x</p>", baseURL: page)
        for _ in 0..<100 where controller.webView.url == nil { try await Task.sleep(for: .milliseconds(50)) }
        try #require(controller.webView.url == page)

        #expect(defaults.string(forKey: WebController.lastURLKey) == page.absoluteString)
        #expect(WebController.initialURL() == page)

        defaults.set("https://example.com/x", forKey: WebController.lastURLKey)   // never shown in the app
        #expect(WebController.initialURL() == PageRules.startURL)
    }
}
