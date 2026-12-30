import XCTest
@testable import Onon

final class TrailDirectionsTests: XCTestCase {
    private func point(_ x: Double, _ y: Double, _ turn: TrailTurn? = nil) -> TrailPoint {
        TrailPoint(latitude: y / 110574, longitude: x / 111319, waypoint: false, direction: turn)
    }

    func testRepeatedCrossingKeepsDifferentMarksInRecordingOrder() {
        let points = [point(0, 0), point(10, 0, .left), point(10, 10, .uTurn),
                      point(10, 0, .right), point(0, 0)]
        let steps = TrailDirections.steps(for: points) { _, _ in nil }
        XCTAssertEqual(steps.map(\.action), [.start, .turn(.left), .turn(.uTurn), .turn(.right), .finish])
        XCTAssertEqual(steps.filter(\.marked).count, 3)
        XCTAssertTrue(steps.allSatisfy { $0.street == nil })
        XCTAssertEqual(steps.last!.metres, 40, accuracy: 0.5)
    }

    func testNamedStreetsUseOutgoingRoadAndKeepReturnLeg() {
        let points = [point(0, 0), point(10, 0), point(20, 0, .straight),
                      point(30, 0), point(40, 0), point(50, 0), point(60, 0)]
        let steps = TrailDirections.steps(for: points) { point, _ in
            (0.00025...0.00040).contains(point.longitude) ? "York Street" : "King Street"
        }
        XCTAssertEqual(steps.map(\.street), ["King Street", "York Street", "King Street", "King Street"])
        XCTAssertEqual(steps.map(\.action), [.start, .turn(.straight), .follow, .finish])
    }

    func testUnmarkedTrailEstimatesTurnsAndIgnoresBriefCrossing() {
        let points = [point(0, 0), point(15, 0), point(30, 0), point(30, 20), point(50, 20)]
        let steps = TrailDirections.steps(for: points) { p, _ in
            p == points[1] ? "Cross street" : "Main path"
        }
        XCTAssertEqual(steps.map(\.action), [.start, .turn(.left), .turn(.right), .finish])
        XCTAssertFalse(steps.contains(where: \.marked))
        XCTAssertFalse(steps.contains { $0.street == "Cross street" })
    }

    func testEmptyAndSparseTrailPreserveFirstAndLastMarks() {
        XCTAssertTrue(TrailDirections.steps(for: []) { _,_ in nil }.isEmpty)
        let steps = TrailDirections.steps(for: [point(0,0,.left),point(1,0,.right)]) { _,_ in nil }
        XCTAssertEqual(steps.map(\.action), [.start, .turn(.left), .turn(.right), .finish])
    }
}
