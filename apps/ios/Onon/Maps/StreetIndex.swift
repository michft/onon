import CoreLocation
import Foundation

/// Reads one block of the bundled street index at a time, off the UI thread.
struct StreetIndex {
    private typealias Roads = [String: [[Double]]]
    private let root = Bundle.main.url(forResource: "Protomaps", withExtension: nil)?
        .appendingPathComponent("streets")
    private var block: [String: Roads] = [:]
    private var blockName = ""

    mutating func street(at point: TrailPoint, toward next: TrailPoint?) -> String? {
        guard let root, abs(point.latitude) < 85 else { return nil }
        let radians = point.latitude * .pi / 180
        let x = (point.longitude + 180) / 360 * 32768
        let y = (1 - asinh(tan(radians)) / .pi) * 16384
        let key = "\(Int(x) >> 3)-\(Int(y) >> 3)"
        if key != blockName {
            blockName = key
            let file = root.appendingPathComponent(key + ".json")
            block = (try? JSONDecoder().decode([String: Roads].self, from: Data(contentsOf: file))) ?? [:]
        }
        guard let roads = block["\(Int(x))-\(Int(y))"] else { return nil }
        let px = (x - floor(x)) * 4096
        let py = (y - floor(y)) * 4096
        let metres = 40_075_017 * cos(radians) / (32768 * 4096)
        let east = ((next?.longitude ?? point.longitude) - point.longitude) * cos(radians)
        let south = point.latitude - (next?.latitude ?? point.latitude)
        let headingLength = hypot(east, south)
        var best = Double.infinity
        var second = Double.infinity
        var street: String?
        for (name, lines) in roads {
            var score = Double.infinity
            for line in lines {
                for i in stride(from: 3, to: line.count, by: 2) {
                    let ax = line[i-3], ay = line[i-2]
                    let dx = line[i-1] - ax, dy = line[i] - ay
                    let lengthSquared = dx * dx + dy * dy
                    guard lengthSquared > 0 else { continue }
                    let t = min(1, max(0, ((px - ax) * dx + (py - ay) * dy) / lengthSquared))
                    let distance = hypot(px - ax - t * dx, py - ay - t * dy) * metres
                    guard distance <= 16 else { continue }
                    // Prefer the road being followed over the one crossing it.
                    let alignment = headingLength > 0.00004
                        ? abs(dx * east + dy * south) / (sqrt(lengthSquared) * headingLength) : 1
                    guard alignment >= 0.65 else { continue }
                    score = min(score, distance + 12 * (1 - alignment))
                }
            }
            if score < best {
                second = best
                best = score
                street = name
            } else {
                second = min(second, score)
            }
        }
        return second - best > 2 ? street : nil
    }
}
