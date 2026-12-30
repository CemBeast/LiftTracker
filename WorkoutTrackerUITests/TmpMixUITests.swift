import XCTest
final class TmpMixUITests: XCTestCase {
    func shot(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    @MainActor func testMix() {
        let app = XCUIApplication(); app.launch()
        let h = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'history'")).firstMatch
        XCTAssert(h.waitForExistence(timeout: 30)); h.tap()
        let tile = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'split mix'")).firstMatch
        XCTAssert(tile.waitForExistence(timeout: 20)); tile.tap()
        let tab = app.buttons["By Split"]
        XCTAssert(tab.waitForExistence(timeout: 20)); XCTAssertFalse(app.buttons["Legs"].exists); shot("1-splits")
        app.buttons["Muscles"].tap(); sleep(1); XCTAssertFalse(app.buttons["Legs"].exists)
        tab.tap(); sleep(1); shot("2-default")
        app.buttons["Legs"].tap(); sleep(1); shot("3-legs")
        app.swipeUp(); sleep(1); shot("4-legs-scrolled"); XCTAssert(app.staticTexts["Also hit"].exists)
        app.swipeDown(); sleep(1)
        let field = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] 'range'")).firstMatch
        field.tap(); sleep(1)
        let f = field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1))
        f.withOffset(CGVector(dx: 0, dy: 155)).tap(); sleep(2); print("TMP \(field.label)"); shot("5-legs-2w")
        field.tap(); sleep(1)
        app.buttons["Full Body"].tap(); sleep(1); shot("6-empty")
    }
}
