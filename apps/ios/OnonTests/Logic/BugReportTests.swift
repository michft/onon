import XCTest
@testable import Onon

final class BugReportTests: XCTestCase {
    func testRequiresEachFieldAndPreservesStepsForReview() {
        var draft = BugReport(workflow: .follow, steps: "Scan\nJoin", expected: "Map", actual: "  \n")
        XCTAssertFalse(draft.isComplete)
        draft.actual = "Blank"
        XCTAssertTrue(draft.isComplete)
        XCTAssertEqual(draft.text(build: "Onon Dev 1.0 (4)", system: "27.1"), """
        Following as hound · Onon Dev 1.0 (4) · iOS 27.1

        Steps to reproduce
        Scan
        Join

        Expected
        Map

        What happened
        Blank
        """)
    }

    func testPublicHandoffContainsOnlyTheFormSelector() {
        XCTAssertEqual(BugReport.issueForm.absoluteString, "https://github.com/michft/onon/issues/new?template=bug.yml")
    }
}
