import Foundation

/// The only automatic context is build metadata and a fixed workflow name.
/// No recording, device identity, pairing, invitation or log objects enter this model.
struct BugReport {
    enum Workflow: String, CaseIterable {
        case home = "Opening Onon"
        case recording = "Recording a trail"
        case share = "Sharing as hare"
        case release = "Releasing the trail"
        case follow = "Following as hound"
        case saved = "Saved trails"
        case pairing = "Pairing or syncing"
        case other = "Something else"
    }

    var workflow: Workflow
    var steps = ""
    var expected = ""
    var actual = ""

    var isComplete: Bool {
        [steps, expected, actual].allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    func text(build: String, system: String) -> String {
        """
        \(workflow.rawValue) · \(build) · iOS \(system)

        Steps to reproduce
        \(steps)

        Expected
        \(expected)

        What happened
        \(actual)
        """
    }

    // Never put a report in a URL, browser history or link preview.
    static let issueForm = URL(string: "https://github.com/michft/onon/issues/new?template=bug.yml")!
}
