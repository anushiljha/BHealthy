import XCTest

/// Run one at a time by the workflow, which deletes the app before the last.
@MainActor
final class FolderCheckUITests: XCTestCase {
    private let app = XCUIApplication()

    func test1PickAndReopen() {
        continueAfterFailure = false
        app.launch()
        pickFolder()
        expect("saved", "passed")
        app.terminate()
        app.launch()
        expect("relaunch", "passed")
        attach("1-reopened")
    }

    func test2NewBuild() {
        continueAfterFailure = false
        app.launch()
        attach("2-new-build")
        expect("newBuild", "passed")
    }

    func test3AfterDelete() {
        continueAfterFailure = false
        app.launch()
        attach("3-fresh")
        expect("saved", "waiting")
        pickFolder()
        attach("3-picked-again")
        expect("outlived", "passed")
    }

    private func pickFolder() {
        app.buttons["pick"].tap()
        let open = app.buttons["Open"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 30))
        sleep(3)
        attach("picker")
        add(XCTAttachment(string: app.debugDescription))
        print("PICKER \(app.debugDescription)")
        print("OPEN ENABLED \(open.isEnabled)")
        open.tap()
        XCTAssertTrue(app.staticTexts["message"].waitForExistence(timeout: 30))
        print("MESSAGE \(app.staticTexts["message"].label)")
        attach("after-pick")
    }

    private func expect(_ check: String, _ state: String) {
        let row = app.descendants(matching: .any)["check-\(check)"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        print("CHECK \(row.label)")
        XCTAssertTrue(row.label.contains(": \(state)"), row.label)
    }

    private func attach(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
