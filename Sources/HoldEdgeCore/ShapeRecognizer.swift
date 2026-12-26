import Foundation

/// Tells drawings apart by laying one over another, in the manner of the $1 and Protractor
/// recognizers. Where a shape is drawn and how big do not matter. Which way up it is and which
/// way it was drawn do.
public enum ShapeRecognizer {
    private static let pointCount = 64
    private static let minimumPoints = 8
    private static let minimumLength = 15.0
    /// A drawing may lean this far (15°) and still be the same shape.
    private static let maximumTurn = Double.pi / 12
    /// An end this near the start, as a fraction of the length, makes a closed shape.
    private static let closedGap = 0.2
    /// How much the heading of the line counts beside where it is. Position alone can hardly tell
    /// a square from a circle; the way each one turns can.
    private static let headingWeight = 0.4
    /// How alike a drawing and a sample must be to count as that shape. Loops need to be closer:
    /// a square laid over a circle already covers most of it.
    static let closedThreshold = 0.88
    static let openThreshold = 0.78
    /// How far ahead of the next best shape the best one must be.
    static let matchLead = 0.03
    /// How alike the drawings that teach one shape must be, which are looser than a match against
    /// the best of them because any two may differ in both directions.
    static let closedAgreement = 0.86
    static let openAgreement = 0.70

    public static func isUsable(_ stroke: [PadPoint]) -> Bool {
        stroke.count >= minimumPoints && length(of: stroke) >= minimumLength
    }

    /// From 0 to 1, where 1 is the same drawing.
    public static func similarity(_ first: [PadPoint], _ second: [PadPoint]) -> Double {
        guard let a = Template(first), let b = Template(second) else { return 0 }
        return similarity(a, b)
    }

    public static func samplesAgree(_ samples: [[PadPoint]]) -> Bool {
        let templates = samples.compactMap { isUsable($0) ? Template($0) : nil }
        guard !templates.isEmpty, templates.count == samples.count else { return false }
        return templates.indices.allSatisfy { i in
            templates.indices.dropFirst(i + 1).allSatisfy { j in
                let both = templates[i].isClosed && templates[j].isClosed
                return similarity(templates[i], templates[j]) >= (both ? closedAgreement : openAgreement)
            }
        }
    }

    public static func match(_ stroke: [PadPoint], in shapes: [TaughtShape]) -> TaughtShape? {
        guard isUsable(stroke), let drawing = Template(stroke) else { return nil }
        // Each shape is as good as its best sample. A sample that is a loop sets the higher bar.
        let ranked = shapes.filter(\.isEnabled)
            .map { shape in
                let scores = shape.samples.compactMap { Template($0) }.map { sample in
                    let score = similarity(drawing, sample)
                    return (score: score, passes: score >= (sample.isClosed ? closedThreshold : openThreshold))
                }
                let best = scores.max { $0.score < $1.score }
                return (shape: shape, score: best?.score ?? 0, passes: best?.passes ?? false)
            }
            .sorted { $0.score > $1.score }
        guard let best = ranked.first, best.passes else { return nil }
        if ranked.count > 1, best.score - ranked[1].score < matchLead { return nil }
        return best.shape
    }

    /// A drawing reduced to evenly spaced points around its centre, at a standard size.
    private struct Template {
        var points: [PadPoint]
        /// The way the line is going at each point, as a vector of length one.
        var headings: [PadPoint]
        var isClosed: Bool

        init?(_ stroke: [PadPoint]) {
            let stroke = stroke.filter { $0.x.isFinite && $0.y.isFinite }
            let total = ShapeRecognizer.length(of: stroke)
            guard total > 0, total.isFinite else { return nil }

            // Smoothing takes the tremor out of a finger, which would otherwise count as length
            // and shift where the evenly spaced points fall.
            // A closed shape is treated as a loop, so that it reads the same from any start.
            let count64 = ShapeRecognizer.pointCount
            let fine = ShapeRecognizer.resample(stroke, to: count64)
            // Judged on the steadied line: a tremor adds length, which would make ends look close.
            let steady = ShapeRecognizer.smooth(fine, loops: false)
            isClosed = steady[0].distance(to: steady[count64 - 1])
                <= ShapeRecognizer.length(of: steady) * ShapeRecognizer.closedGap
            var even = isClosed ? ShapeRecognizer.smooth(fine, loops: true) : steady
            if isClosed { even.append(even[0]) }
            even = ShapeRecognizer.resample(even, to: isClosed ? count64 + 1 : count64)
            if isClosed { even.removeLast() }

            let count = Double(even.count)
            let cx = even.reduce(0) { $0 + $1.x } / count
            let cy = even.reduce(0) { $0 + $1.y } / count
            // One scale for both directions, so that a line stays a line.
            let radius = (even.reduce(0) { $0 + pow($1.x - cx, 2) + pow($1.y - cy, 2) } / count).squareRoot()
            guard radius > 0, radius.isFinite else { return nil }
            points = even.map { PadPoint(x: ($0.x - cx) / radius, y: ($0.y - cy) / radius) }
            headings = ShapeRecognizer.headings(of: points, loops: isClosed)
        }
    }

    private static func similarity(_ first: Template, _ second: Template) -> Double {
        // A closed shape can be begun anywhere along it, so find the start that lines up best.
        var start = 0
        var turn = 0.0
        var best = -Double.infinity
        for candidate in first.isClosed && second.isClosed ? 0..<pointCount : 0..<1 {
            let fit = fit(first, to: second, from: candidate)
            if fit.quality > best {
                best = fit.quality
                start = candidate
                turn = fit.turn
            }
        }
        let (sine, cosine) = (sin(turn), cos(turn))
        func gap(_ a: PadPoint, _ b: PadPoint) -> Double {
            hypot(a.x * cosine - a.y * sine - b.x, a.x * sine + a.y * cosine - b.y)
        }
        var sum = 0.0
        for i in 0..<pointCount {
            let j = (i + start) % pointCount
            sum += gap(first.points[j], second.points[i])
            sum += headingWeight * gap(first.headings[j], second.headings[i])
        }
        return min(max(1 - sum / Double(pointCount), 0), 1)
    }

    /// The turn that lays the first drawing best over the second, and how good that fit is.
    private static func fit(_ first: Template, to second: Template, from start: Int) -> (turn: Double, quality: Double) {
        var dot = 0.0
        var cross = 0.0
        func add(_ a: PadPoint, _ b: PadPoint, weight: Double) {
            dot += weight * (a.x * b.x + a.y * b.y)
            cross += weight * (a.x * b.y - a.y * b.x)
        }
        for i in 0..<pointCount {
            let j = (i + start) % pointCount
            add(first.points[j], second.points[i], weight: 1)
            add(first.headings[j], second.headings[i], weight: headingWeight)
        }
        let turn = min(max(atan2(cross, dot), -maximumTurn), maximumTurn)
        return (turn, dot * cos(turn) + cross * sin(turn))
    }

    private static func headings(of points: [PadPoint], loops: Bool) -> [PadPoint] {
        let count = points.count
        return points.indices.map { i in
            let a = points[loops ? (i - 3 + count) % count : max(i - 3, 0)]
            let b = points[loops ? (i + 3) % count : min(i + 3, count - 1)]
            let length = a.distance(to: b)
            guard length > 0 else { return PadPoint(x: 0, y: 0) }
            return PadPoint(x: (b.x - a.x) / length, y: (b.y - a.y) / length)
        }
    }

    private static func length(of stroke: [PadPoint]) -> Double {
        zip(stroke, stroke.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
    }

    /// `count` points spaced evenly along a stroke that has some length.
    private static func resample(_ stroke: [PadPoint], to count: Int) -> [PadPoint] {
        let step = length(of: stroke) / Double(count - 1)
        var result = [stroke[0]]
        var travelled = 0.0
        for (a, b) in zip(stroke, stroke.dropFirst()) {
            let segment = a.distance(to: b)
            guard segment > 0 else { continue }
            while result.count < count - 1, Double(result.count) * step <= travelled + segment {
                let fraction = (Double(result.count) * step - travelled) / segment
                result.append(PadPoint(x: a.x + (b.x - a.x) * fraction, y: a.y + (b.y - a.y) * fraction))
            }
            travelled += segment
        }
        while result.count < count { result.append(stroke[stroke.count - 1]) }
        return result
    }

    /// Each point averaged with its neighbours. Unless the stroke loops, less of them are used
    /// near the ends, so that those stay put.
    private static func smooth(_ points: [PadPoint], loops: Bool) -> [PadPoint] {
        let count = points.count
        return points.indices.map { i in
            let reach = loops ? 2 : min(2, i, count - 1 - i)
            var x = 0.0
            var y = 0.0
            for offset in -reach...reach {
                let point = points[(i + offset + count) % count]
                x += point.x
                y += point.y
            }
            let used = Double(2 * reach + 1)
            return PadPoint(x: x / used, y: y / used)
        }
    }
}
