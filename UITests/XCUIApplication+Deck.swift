import XCTest

extension XCUIApplication {
    /// Launches Scout with `arguments` and waits until the Today deck shows its first card.
    @MainActor
    static func launchedOnDeck(_ arguments: [String], timeout: TimeInterval) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(app.otherElements["deck.card"].firstMatch.waitForExistence(timeout: timeout), "The Today deck should show a card")
        return app
    }
}
