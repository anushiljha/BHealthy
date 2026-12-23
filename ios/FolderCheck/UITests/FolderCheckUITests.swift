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
        // The picker starts on Recents, where nothing can be opened.
        let browse = app.tabBars.buttons["Browse"].firstMatch
        if browse.waitForExistence(timeout: 10) { browse.tap() }
        sleep(3)
        show("browse")
        let phone = app.cells.containing(.staticText, identifier: "On My iPhone").firstMatch
        if phone.exists {
            phone.tap()
            sleep(3)
            show("on-my-iphone")
        }
        print("ITSELF CAN BE PICKED \(open.isEnabled)")
        if !open.isEnabled {
            let folder = app.cells.containing(.staticText, identifier: "Check").firstMatch
            if !folder.exists {
                app.buttons["OverflowBarButtonItem"].firstMatch.tap()
                app.buttons["New Folder"].firstMatch.tap()
                sleep(2)
                app.typeText("Check\n")
                sleep(2)
                show("new-folder")
            }
            folder.tap()
            sleep(2)
            show("inside")
        }
        open.tap()
        XCTAssertTrue(app.staticTexts["message"].waitForExistence(timeout: 30))
        print("MESSAGE \(app.staticTexts["message"].label)")
        attach("after-pick")
    }

    private func show(_ name: String) {
        attach(name)
        print("SCREEN \(name)\n\(app.debugDescription)")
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
