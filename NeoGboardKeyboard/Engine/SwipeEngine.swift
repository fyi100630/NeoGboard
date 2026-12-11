import CoreGraphics
import Foundation

final class SwipeEngine {
    static let shared = SwipeEngine()

    private let sampleCount = 24

    private init() {}

    /// Decode a swipe stroke across QWERTY keys into top candidate words.
    func decode(
        points: [CGPoint],
        keyFrames: [Character: CGRect],
        keyboardWidth: CGFloat,
        capitalized: Bool,
        limit: Int = 3
    ) -> [String] {
        guard points.count >= 4, keyboardWidth > 10 else { return [] }
        let length = totalLength(points)
        guard length > keyboardWidth * 0.14 else { return [] }

        let keyCenters = keyFrames.mapValues { CGPoint(x: $0.midX, y: $0.midY) }
        guard let firstPoint = points.first, let lastPoint = points.last else { return [] }

        let startKeys = closestKeys(to: firstPoint, in: keyCenters, count: 2)
        let endKeys = closestKeys(to: lastPoint, in: keyCenters, count: 2)
        guard !startKeys.isEmpty, !endKeys.isEmpty else { return [] }

        let resampledInput = resample(points, count: sampleCount)
        let normScale = max(keyboardWidth, 1.0)

        var scored: [(String, CGFloat)] = []
        let dictionary = WordDictionary.shared

        for word in dictionary.allWords {
            guard word.count >= 2 else { continue }
            guard let firstChar = word.first, let lastChar = word.last else { continue }
            guard startKeys.contains(firstChar), endKeys.contains(lastChar) else { continue }

            // Build ideal polyline from key centers (dedup adjacent repeated letters like "hello" -> h-e-l-o)
            var idealPoints: [CGPoint] = []
            var prev: Character?
            var valid = true
            for ch in word {
                if ch == "'" { continue }
                if ch == prev { continue }
                guard let center = keyCenters[ch] else {
                    valid = false
                    break
                }
                idealPoints.append(center)
                prev = ch
            }
            guard valid, idealPoints.count >= 2 else { continue }

            let idealResampled = resample(idealPoints, count: sampleCount)
            var distSum: CGFloat = 0
            for i in 0..<sampleCount {
                let dx = resampledInput[i].x - idealResampled[i].x
                let dy = resampledInput[i].y - idealResampled[i].y
                distSum += hypot(dx, dy)
            }
            let avgDist = (distSum / CGFloat(sampleCount)) / normScale

            // Start & end precision bonus
            let startDist = hypot(firstPoint.x - idealPoints[0].x, firstPoint.y - idealPoints[0].y) / normScale
            let endDist = hypot(lastPoint.x - idealPoints[idealPoints.count - 1].x, lastPoint.y - idealPoints[idealPoints.count - 1].y) / normScale

            // Slight frequency bonus so common words beat rare geometric near-ties
            let rank = CGFloat(dictionary.rank(for: word))
            let freqPenalty = min(rank / 12000.0, 0.08)

            let totalScore = avgDist + 0.35 * (startDist + endDist) + freqPenalty
            if totalScore < 0.30 {
                scored.append((word, totalScore))
            }
        }

        scored.sort { $0.1 < $1.1 }

        var results: [String] = []
        var seen: Set<String> = []
        for (word, _) in scored {
            if seen.insert(word).inserted {
                if word == "i" || word.hasPrefix("i'") || capitalized {
                    results.append(word.prefix(1).uppercased() + word.dropFirst())
                } else {
                    results.append(word)
                }
                if results.count >= limit { break }
            }
        }
        return results
    }

    private func closestKeys(to point: CGPoint, in centers: [Character: CGPoint], count: Int) -> Set<Character> {
        let sorted = centers.sorted { lhs, rhs in
            hypot(lhs.value.x - point.x, lhs.value.y - point.y) <
            hypot(rhs.value.x - point.x, rhs.value.y - point.y)
        }
        return Set(sorted.prefix(count).map { $0.key })
    }

    private func totalLength(_ pts: [CGPoint]) -> CGFloat {
        guard pts.count > 1 else { return 0 }
        var sum: CGFloat = 0
        for i in 1..<pts.count {
            sum += hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)
        }
        return sum
    }

    private func resample(_ pts: [CGPoint], count: Int) -> [CGPoint] {
        guard pts.count > 1, count > 1 else {
            return Array(repeating: pts.first ?? .zero, count: count)
        }

        let total = totalLength(pts)
        guard total > 0.001 else {
            return Array(repeating: pts[0], count: count)
        }

        let interval = total / CGFloat(count - 1)
        var working = pts
        var result: [CGPoint] = [working[0]]
        var accumulated: CGFloat = 0

        var i = 1
        while i < working.count {
            let p1 = working[i - 1]
            let p2 = working[i]
            let d = hypot(p2.x - p1.x, p2.y - p1.y)
            if accumulated + d >= interval && d > 0.0001 {
                let t = (interval - accumulated) / d
                let nx = p1.x + t * (p2.x - p1.x)
                let ny = p1.y + t * (p2.y - p1.y)
                let newPt = CGPoint(x: nx, y: ny)
                result.append(newPt)
                working.insert(newPt, at: i)
                accumulated = 0
                i += 1
            } else {
                accumulated += d
                i += 1
            }
        }

        while result.count < count {
            result.append(pts.last ?? .zero)
        }
        return Array(result.prefix(count))
    }
}
