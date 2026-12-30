import CoreLocation
import XCTest
@testable import Onon

final class TrailProgressTests: XCTestCase {
    private let epoch = Date(timeIntervalSince1970: 1000)
    private func point(_ x: Double, _ y: Double = 0) -> TrailPoint {
        TrailPoint(latitude: y / 110574, longitude: x / 111319, waypoint: false)
    }
    private func walk(_ progress: inout TrailProgress, _ trail: [TrailPoint],
                      _ x: Double, _ y: Double, _ seconds: Double, accuracy: Double = 4, age: Double = 0) {
        let time = epoch.addingTimeInterval(seconds)
        let fix = CLLocation(coordinate: point(x, y).coordinate, altitude: 0, horizontalAccuracy: accuracy,
                             verticalAccuracy: -1, timestamp: time)
        progress.observe(fix, on: trail, now: time.addingTimeInterval(age))
    }

    func testRequiresFreshAccurateStartInsideTwentyMetres() {
        let trail = [point(0), point(10), point(20)]
        var progress = TrailProgress()
        walk(&progress, trail, 21, 0, 0)
        walk(&progress, trail, 0, 0, 1, accuracy: 21)
        walk(&progress, trail, 0, 0, 2, age: 30)
        XCTAssertEqual(progress.count, 0)
        walk(&progress, trail, -19, 0, 3)
        XCTAssertEqual(progress.count, 1)
    }

    func testSparsePointEntersRadiusBeforeReachingIt() {
        let trail = [point(0), point(35), point(35, 6), point(0, 6)]
        var progress = TrailProgress()
        walk(&progress, trail, 0, 0, 0)
        walk(&progress, trail, 14, 0, 5)
        XCTAssertEqual(progress.count, 1)
        walk(&progress, trail, 16, 0, 6)
        XCTAssertEqual(progress.count, 2)
    }

    func testNearParallelReturnWaitsForActualTurn() {
        let trail = [point(0), point(5), point(10), point(15), point(15, 5), point(10, 5), point(5, 5)]
        var progress = TrailProgress()
        walk(&progress, trail, 0, 0, 0)
        walk(&progress, trail, 10, 4, 4)
        XCTAssertEqual(progress.count, 3)
        walk(&progress, trail, 15, 0, 6)
        walk(&progress, trail, 15, 0, 8)
        XCTAssertEqual(progress.count, 4)
        walk(&progress, trail, 15, 5, 10)
        walk(&progress, trail, 5, 5, 14)
        XCTAssertEqual(progress.count, trail.count)
    }

    func testExactRetraceRequiresReverseMovement() {
        let trail = [point(0), point(5), point(10), point(5), point(0)]
        var progress = TrailProgress()
        walk(&progress, trail, 0, 0, 0)
        walk(&progress, trail, 10, 0, 3)
        walk(&progress, trail, 12, 0, 4)
        XCTAssertEqual(progress.count, 3)
        walk(&progress, trail, 0, 0, 8)
        XCTAssertEqual(progress.count, 5)
    }

    func testCrossingGapWrongDirectionJumpAndOldFixHold() {
        let trail = [point(0), point(10), point(20), point(50), point(0)]
        var progress = TrailProgress()
        walk(&progress, trail, 0, 0, 0)
        walk(&progress, trail, -5, 0, 2)
        walk(&progress, trail, 20, 0, 0.5)
        XCTAssertEqual(progress.count, 1)
        walk(&progress, trail, 20, 0, 3)
        XCTAssertEqual(progress.count, 3)
        walk(&progress, trail, 0, 0, 10)
        XCTAssertEqual(progress.count, 3)
    }
}
