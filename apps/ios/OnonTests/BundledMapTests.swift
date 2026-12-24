import Foundation
import XCTest
@testable import Onon

final class BundledMapTests: XCTestCase {
    func testStreetNamesFromBundledTilesAndOutsideCoverage() {
        var index = StreetIndex()
        func street(_ latitude: Double, _ longitude: Double) -> String? {
            index.street(at: TrailPoint(latitude: latitude, longitude: longitude, waypoint: false), toward: nil)
        }
        XCTAssertEqual(street(-33.86671747, 151.20580494), "York Street")
        XCTAssertEqual(street(-37.81439281, 144.96245518), "Bourke Street")
        // At an intersection, use the outgoing leg or leave the name unknown.
        XCTAssertNil(street(-33.8670148, 151.2058318))
        XCTAssertNil(street(-37.8141703, 144.9632156))
        let junction = TrailPoint(latitude: -33.8670148, longitude: 151.2058318, waypoint: false)
        let north = TrailPoint(latitude: -33.86671747, longitude: 151.20580494, waypoint: false)
        XCTAssertEqual(index.street(at: junction, toward: north), "York Street")
        XCTAssertNil(street(0, 0))
    }

    func testPackagedLightAndDarkStylesHaveLocalMapFontsAndSprites() throws {
        for dark in [false, true] {
            let styleURL = try XCTUnwrap(BundledMap.styleURL(dark: dark))
            let style = try JSONDecoder().decode(PackagedStyle.self, from: Data(contentsOf: styleURL))
            let source = try XCTUnwrap(style.sources["protomaps"])
            XCTAssertTrue(source.url.hasPrefix("pmtiles://file://"))
            let archive = try XCTUnwrap(URL(string: String(source.url.dropFirst("pmtiles://".count))))
            XCTAssertEqual(Data(try Data(contentsOf: archive).prefix(7)), Data("PMTiles".utf8))
            for font in ["Noto Sans Regular", "Noto Sans Italic", "Noto Sans Medium"] {
                let glyphs = style.glyphs
                    .replacingOccurrences(of: "{fontstack}", with: font)
                    .replacingOccurrences(of: "{range}", with: "0-255")
                try assertLocalResource(glyphs)
            }
            for suffix in [".json", ".png", "@2x.json", "@2x.png"] {
                try assertLocalResource(style.sprite + suffix)
            }
        }
    }

    func testPackagedArchiveCoversSydneyAndMelbourne() throws {
        let resources = try XCTUnwrap(Bundle.main.url(forResource: "Protomaps", withExtension: nil))
        let header = try Data(contentsOf: resources.appending(path: BundledMap.archiveName)).prefix(127)
        func degrees(_ offset: Int) -> Double {
            let raw = header.subdata(in: offset..<offset + 4).withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }
            return Double(Int32(littleEndian: raw)) / 10_000_000
        }
        let (west, south, east, north) = (degrees(102), degrees(106), degrees(110), degrees(114))
        for (latitude, longitude) in [(-33.8685, 151.2024), (-37.8136, 144.9631)] {
            XCTAssertTrue((west...east).contains(longitude) && (south...north).contains(latitude))
        }
    }

    private func assertLocalResource(_ value: String) throws {
        let url = try XCTUnwrap(URL(string: value))
        XCTAssertTrue(url.isFileURL)
        XCTAssertFalse(try Data(contentsOf: url).isEmpty)
    }

    func testBundledStyleUsesEscapedLocalResourcesForArchiveFontsAndSprites() {
        let template = """
        {"url":"pmtiles://__MAP_ROOT__/onon-regions.pmtiles","glyphs":"__MAP_ROOT__/fonts/{fontstack}/{range}.pbf","sprite":"__MAP_ROOT__/sprites/v4/dark"}
        """
        let resources = URL(fileURLWithPath: "/tmp/Onon Test.app/Protomaps", isDirectory: true)
        let style = BundledMap.resolvedStyle(template, resourceURL: resources)

        XCTAssertTrue(style.contains("pmtiles://file:///tmp/Onon%20Test.app/Protomaps/onon-regions.pmtiles"))
        XCTAssertTrue(style.contains("file:///tmp/Onon%20Test.app/Protomaps/fonts/{fontstack}/{range}.pbf"))
        XCTAssertTrue(style.contains("file:///tmp/Onon%20Test.app/Protomaps/sprites/v4/dark"))
        XCTAssertFalse(style.contains("__MAP_ROOT__"))
        XCTAssertFalse(style.contains("http"))
    }
}

private struct PackagedStyle: Decodable {
    struct Source: Decodable { let url: String }
    let sources: [String: Source]
    let glyphs: String
    let sprite: String
}
