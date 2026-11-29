import Foundation
import Testing
import UserNotifications
@testable import EishockeyGameCenter

@MainActor @Suite struct NotificationRouterTests {
    /// The system calls the delegate off the main thread. The completion handler it passes must be
    /// called on the main thread: UIKit hands it to -[UIApplication _performBlockAfterCATransactionCommitSynchronizes:],
    /// which aborts with "Call must be made on main thread" otherwise.
    @Test func completionHandlerRunsOnMainThread() async {
        let selector = NSSelectorFromString("userNotificationCenter:willPresentNotification:withCompletionHandler:")
        typealias WillPresent = @convention(c) (AnyObject, Selector, AnyObject, AnyObject, @convention(block) (UInt) -> Void) -> Void

        let router = Box(NotificationRouter())
        #expect(router.value.responds(to: selector))
        let imp = Box(unsafeBitCast(router.value.method(for: selector), to: WillPresent.self))
        let sel = Box(selector)
        let ranOnMain = Box(false)

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.global().async {
                // willPresent ignores the notification, so the router stands in for it.
                callWillPresent(imp.value, router.value, sel.value) { _ in
                    ranOnMain.value = Thread.isMainThread
                    continuation.resume()
                }
            }
        }
        #expect(ranOnMain.value, "completion handler must be called on the main thread")
    }
}

/// The escaping parameter keeps Swift from marking the block noescape: the async bridge stores it.
private func callWillPresent(
    _ imp: @convention(c) (AnyObject, Selector, AnyObject, AnyObject, @convention(block) (UInt) -> Void) -> Void,
    _ router: AnyObject, _ selector: Selector,
    completion: @escaping @convention(block) (UInt) -> Void
) {
    imp(router, selector, UNUserNotificationCenter.current(), router, completion)
}

private final class Box<T>: @unchecked Sendable {
    var value: T
    init(_ value: T) { self.value = value }
}
