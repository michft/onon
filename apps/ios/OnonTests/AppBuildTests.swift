import XCTest
@testable import Onon

final class AppBuildTests: XCTestCase {
    func testInstalledIdentityIsConsistent() {
        #if DEBUG
        XCTAssertEqual(Bundle.main.bundleIdentifier, "au.local.onon.dev")
        XCTAssertEqual(AppBuild.name, "Onon Dev")
        XCTAssertEqual(AppBuild.scheme, "onon-dev")
        #else
        XCTAssertEqual(Bundle.main.bundleIdentifier, "au.local.onon")
        XCTAssertEqual(AppBuild.name, "Onon")
        XCTAssertEqual(AppBuild.scheme, "onon")
        #endif
        XCTAssertNotNil(Int(AppBuild.number))
        XCTAssertFalse(AppBuild.label.contains("?"))
    }
}
