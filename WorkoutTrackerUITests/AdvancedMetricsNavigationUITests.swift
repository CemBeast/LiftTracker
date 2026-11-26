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

        // Exact match: mid-workout, an exercise's history link also has
        // "history" in its label and would win a CONTAINS search.
        app.buttons.matching(NSPredicate(format: "label ==[c] %@", "History")).firstMatch.tap()

        let tile = button(app, containing: "Advanced Metrics")
        // The grid is lazy: a tile below the fold may not exist until scrolled
        // to, so scroll first rather than waiting for it in place.
        for _ in 0..<4 where !(tile.exists && tile.isHittable) { app.swipeUp() }
        XCTAssertTrue(tile.waitForExistence(timeout: 5))
        tile.tap()

        // BEGINSWITH: the History tile still sits under the hub, and its
        // label lists "Weekly Sets" too — a CONTAINS search can tap that.
        let weeklySets = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Weekly Sets")).firstMatch
        XCTAssertTrue(weeklySets.waitForExistence(timeout: 5))
        weeklySets.tap()

        // Only the Weekly Sets screen has these column captions.
        let caption = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Goal")).firstMatch
        XCTAssertTrue(caption.waitForExistence(timeout: 5), "Tapping Weekly Sets didn't open it")
    }
}
