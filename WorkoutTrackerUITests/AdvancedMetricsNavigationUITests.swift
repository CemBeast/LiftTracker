//
//  AdvancedMetricsNavigationUITests.swift
//  WorkoutTrackerUITests
//

import XCTest

/// History's navigation path is typed to its own routes, so a screen pushed
/// from deeper in that stack can silently do nothing on tap. This walks the
/// real path: History → Advanced Metrics → Weekly Sets.
final class AdvancedMetricsNavigationUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func button(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    @MainActor
    func testWeeklySetsOpensFromTheHub() throws {
        let app = XCUIApplication()
        app.launch()

        button(app, containing: "History").tap()

        let tile = button(app, containing: "Advanced Metrics")
        XCTAssertTrue(tile.waitForExistence(timeout: 5))
        for _ in 0..<3 where !tile.isHittable { app.swipeUp() }
        tile.tap()

        let weeklySets = button(app, containing: "Weekly Sets")
        XCTAssertTrue(weeklySets.waitForExistence(timeout: 5))
        weeklySets.tap()

        // Only the Weekly Sets screen has these column captions.
        let caption = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Goal")).firstMatch
        XCTAssertTrue(caption.waitForExistence(timeout: 5), "Tapping Weekly Sets didn't open it")
    }
}
