import XCTest
@testable import Exeunt

final class QuitPolicyTests: XCTestCase {
    private let textEdit = "com.apple.TextEdit"

    func testQuitsWhenLastWindowCloses() {
        XCTAssertTrue(QuitPolicy().shouldQuit(bundleID: textEdit, windowsBefore: 1, after: .standard(0)))
        XCTAssertTrue(QuitPolicy().shouldQuit(bundleID: textEdit, windowsBefore: 3, after: .standard(0)))
    }

    func testKeepsAppWithWindowsLeftOrNoneToStartWith() {
        XCTAssertFalse(QuitPolicy().shouldQuit(bundleID: textEdit, windowsBefore: 2, after: .standard(1)))
        XCTAssertFalse(QuitPolicy().shouldQuit(bundleID: textEdit, windowsBefore: 0, after: .standard(0)))
        XCTAssertFalse(QuitPolicy().shouldQuit(bundleID: textEdit, windowsBefore: 1, after: WindowReading(listed: nil, elsewhere: 0)))
    }

    func testNeverQuitsFinderOrItself() {
        let policy = QuitPolicy(mode: .onlyListed, list: QuitPolicy.neverQuit)
        for id in QuitPolicy.neverQuit {
            XCTAssertFalse(QuitPolicy().shouldQuit(bundleID: id, windowsBefore: 1, after: .standard(0)))
            XCTAssertFalse(policy.shouldQuit(bundleID: id, windowsBefore: 1, after: .standard(0)))
        }
        XCTAssertFalse(QuitPolicy().shouldQuit(bundleID: nil, windowsBefore: 1, after: .standard(0)))
    }

    func testExclusionList() {
        let policy = QuitPolicy(mode: .allExcept, list: [textEdit])
        XCTAssertFalse(policy.shouldQuit(bundleID: textEdit, windowsBefore: 1, after: .standard(0)))
        XCTAssertTrue(policy.shouldQuit(bundleID: "com.apple.iCal", windowsBefore: 1, after: .standard(0)))
    }

    func testOnlyListedMode() {
        let policy = QuitPolicy(mode: .onlyListed, list: [textEdit])
        XCTAssertTrue(policy.shouldQuit(bundleID: textEdit, windowsBefore: 1, after: .standard(0)))
        XCTAssertFalse(policy.shouldQuit(bundleID: "com.apple.iCal", windowsBefore: 1, after: .standard(0)))
    }

    func testDisabledNeverQuits() {
        let policy = QuitPolicy(enabled: false)
        XCTAssertFalse(policy.shouldQuit(bundleID: textEdit, windowsBefore: 1, after: .standard(0)))
    }

    // MARK: Windows that are still there (GitHub issue 1: going full screen quit the app)

    private func quits(before: Int = 1, _ after: WindowReading) -> Bool {
        QuitPolicy().shouldQuit(bundleID: textEdit, windowsBefore: before, after: after)
    }

    /// As read on macOS 26.6 while a window goes in and out of full screen: listed, but as unknown.
    func testGoingFullScreenKeepsTheApp() {
        let going = WindowReading(listed: [.init(subrole: kAXUnknownSubrole), .init(subrole: kAXUnknownSubrole)], elsewhere: 1)
        XCTAssertEqual(going.standard, 0)
        XCTAssertFalse(quits(going))
        XCTAssertTrue(going.isChanging)
    }

    func testClosingTheDesktopWindowKeepsAnAppWithOneFullScreenOrOnAnotherSpace() {
        XCTAssertFalse(quits(before: 2, WindowReading(listed: [], elsewhere: 1)))
    }

    func testMinimisedWindowThatSaysItIsADialogKeepsTheApp() {
        let minimised = WindowReading(listed: [.init(subrole: kAXDialogSubrole, minimised: true)], elsewhere: 0)
        XCTAssertFalse(quits(minimised))
        XCTAssertEqual(minimised.standard, 1)
    }

    func testOpenDialogKeepsTheAppButIsNotAWindowToClose() {
        let dialog = WindowReading(listed: [.init(subrole: kAXDialogSubrole)], elsewhere: 1)
        XCTAssertFalse(quits(dialog))
        XCTAssertEqual(dialog.standard, 0)
    }

    func testUnreadableWindowsKeepTheApp() {
        XCTAssertFalse(quits(WindowReading(listed: [], elsewhere: nil)))
        XCTAssertFalse(quits(WindowReading(listed: nil, elsewhere: 0)))
        XCTAssertFalse(quits(WindowReading(listed: [.init(subrole: "")], elsewhere: 0)))
    }

    func testLooksAgainOnlyWhileAWindowIsNeitherListedNorGone() {
        XCTAssertTrue(WindowReading(listed: [], elsewhere: 1).isChanging)
        XCTAssertFalse(WindowReading(listed: [], elsewhere: 0).isChanging)
        XCTAssertFalse(WindowReading.standard(1).isChanging)
    }
}

private extension WindowReading {
    /// `count` ordinary windows on the Space showing now.
    static func standard(_ count: Int) -> WindowReading {
        WindowReading(listed: Array(repeating: Listed(subrole: kAXStandardWindowSubrole), count: count), elsewhere: count)
    }
}
