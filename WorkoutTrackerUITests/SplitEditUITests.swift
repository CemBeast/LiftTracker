//
//  SplitEditUITests.swift
//  WorkoutTrackerUITests
//

import XCTest

/// Start → [EDIT] → tap a split you made → change its name and groups. Walks
/// the real taps, because the grid's cards open the editor through a tap
/// gesture inside a reorder cell, not a Button — the kind of path a unit test
/// can't see break.
final class SplitEditUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func button(_ app: XCUIApplication, _ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
    }

    @MainActor
    func testACustomSplitCanBeRenamedAndRegrouped() throws {
        let app = XCUIApplication()
        app.launch()
        button(app, "Workout").tap()

        // Make one, with a unique name so earlier runs' leftovers can't match.
        let name = "Edit\(Int.random(in: 1000...9999))"
        let add = button(app, "+ Add Split")
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name + "\n")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Biceps")).firstMatch.tap()
        button(app, "Create Split").tap()

        // Edit mode, then tap the new card.
        let edit = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Edit")).firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        edit.tap()
        let card = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", name)).firstMatch
        for _ in 0..<4 where !(card.exists && card.isHittable) { app.swipeUp() }
        XCTAssertTrue(card.waitForExistence(timeout: 5), "new split's card isn't on the grid")
        card.tap()

        // The editor should open with an editable name.
        let editor = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Edit Split")).firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5), "tapping the card didn't open the editor")
        let nameField = app.textFields.firstMatch
        XCTAssertTrue(nameField.exists, "no editable name field for a custom split")
        XCTAssertEqual(nameField.value as? String, name)

        nameField.tap()
        nameField.typeText("X\n")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Triceps")).firstMatch.tap()
        button(app, "Save Changes").tap()

        let renamed = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", name + "X")).firstMatch
        XCTAssertTrue(renamed.waitForExistence(timeout: 5), "rename didn't stick")
    }
}
