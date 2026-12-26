import Foundation
import Testing

@testable import HoldEdgeCore

/// A repeatable source of randomness (SplitMix64).
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Drawings as a finger would make them.
enum Drawn: String, CaseIterable {
    case circle, square, triangle, vee, caret, ell, zed, ess, rightwards, leftwards, downwards, upwards, check

    /// The corners, in a box one unit across.
    var outline: [(Double, Double)] {
        switch self {
        case .circle:
            (0...72).map { i in
                let angle = Double(i) / 72 * 2 * .pi - .pi / 2
                return (0.5 + 0.5 * cos(angle), 0.5 + 0.5 * sin(angle))
            }
        case .square: [(0, 0), (1, 0), (1, 1), (0, 1), (0, 0)]
        case .triangle: [(0.5, 0), (1, 0.87), (0, 0.87), (0.5, 0)]
        case .vee: [(0, 0), (0.5, 1), (1, 0)]
        case .caret: [(0, 1), (0.5, 0), (1, 1)]
        case .ell: [(0, 0), (0, 1), (0.7, 1)]
        case .zed: [(0, 0), (1, 0), (0, 1), (1, 1)]
        case .ess:
            // Two arcs: anticlockwise round the top, then clockwise round the bottom.
            (0...30).map { i in
                let angle = (-0.25 - Double(i) / 30 * 1.25) * .pi
                return (0.5 + 0.25 * cos(angle), 0.25 + 0.25 * sin(angle))
            }
                + (1...30).map { i in
                    let angle = (-0.5 + Double(i) / 30 * 1.25) * .pi
                    return (0.5 + 0.25 * cos(angle), 0.75 + 0.25 * sin(angle))
                }
        case .rightwards: [(0, 0), (1, 0)]
        case .leftwards: [(1, 0), (0, 0)]
        case .downwards: [(0, 0), (0, 1)]
        case .upwards: [(0, 1), (0, 0)]
        case .check: [(0, 0.55), (0.3, 0.9), (1, 0)]
        }
    }

    var isClosed: Bool { self == .circle || self == .square || self == .triangle }

    /// One drawing: `size` millimetres across, turned by `degrees`, with a trembling finger that
    /// speeds up and slows down. `begin` moves where a closed shape is started from.
    func stroke(
        size: Double = 40, degrees: Double = 0, jitter: Double = 0, unevenness: Double = 0,
        begin: Double = 0, random: inout SeededGenerator
    ) -> [PadPoint] {
        let corners = outline
        var lengths = [0.0]
        for (a, b) in zip(corners, corners.dropFirst()) {
            lengths.append(lengths[lengths.count - 1] + hypot(b.0 - a.0, b.1 - a.1))
        }
        let total = lengths[lengths.count - 1]
        let count = Int.random(in: 40...90, using: &random)
        let phase = Double.random(in: 0...(2 * .pi), using: &random)
        let angle = degrees * .pi / 180
        return (0..<count).map { i in
            var t = Double(i) / Double(count - 1)
            t += unevenness * (sin(2 * .pi * 2 * t + phase) - sin(phase)) / (4 * .pi)
            t = min(max(t, 0), 1)
            if begin > 0 { t = (t + begin).truncatingRemainder(dividingBy: 1) }
            let along = t * total
            let k = max(1, lengths.firstIndex { $0 >= along } ?? corners.count - 1)
            let f = (along - lengths[k - 1]) / (lengths[k] - lengths[k - 1])
            let x = (corners[k - 1].0 + (corners[k].0 - corners[k - 1].0) * f) * size
            let y = (corners[k - 1].1 + (corners[k].1 - corners[k - 1].1) * f) * size
            return PadPoint(
                x: 50 + x * cos(angle) - y * sin(angle) + Double.random(in: -jitter...jitter, using: &random),
                y: 30 + x * sin(angle) + y * cos(angle) + Double.random(in: -jitter...jitter, using: &random))
        }
    }

    func variant(random: inout SeededGenerator) -> [PadPoint] {
        stroke(
            size: 40 * Double.random(in: 0.6...1.6, using: &random),
            degrees: Double.random(in: -10...10, using: &random),
            jitter: 1, unevenness: 0.7,
            begin: isClosed ? Double.random(in: 0..<1, using: &random) : 0,
            random: &random)
    }

    func taught(random: inout SeededGenerator) -> TaughtShape {
        let samples = (0..<TaughtShape.samplesNeeded).map { _ in
            stroke(
                degrees: Double.random(in: -4...4, using: &random), jitter: 0.5, unevenness: 0.3,
                random: &random)
        }
        return TaughtShape(name: rawValue, samples: samples, action: .mute)
    }
}

private func scribble(random: inout SeededGenerator) -> [PadPoint] {
    (0..<12).map { _ in
        PadPoint(x: .random(in: 10...70, using: &random), y: .random(in: 10...60, using: &random))
    }
}

@Suite struct ShapeRecognizerTests {
    @Test func everyVariantMatchesItsOwnShapeAndNoOther() {
        var random = SeededGenerator(seed: 1)
        let shapes = Drawn.allCases.map { $0.taught(random: &random) }
        var wrong: [String] = []
        for drawn in Drawn.allCases {
            for _ in 0..<200 {
                let found = ShapeRecognizer.match(drawn.variant(random: &random), in: shapes)?.name
                if found != drawn.rawValue { wrong.append("\(drawn) as \(found ?? "nothing")") }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(20))")
    }

    @Test func noShapeAloneIsMistakenForAnother() {
        var random = SeededGenerator(seed: 2)
        var wrong: [String] = []
        for taught in Drawn.allCases {
            let shape = taught.taught(random: &random)
            for drawn in Drawn.allCases where drawn != taught {
                for _ in 0..<50 where ShapeRecognizer.match(drawn.variant(random: &random), in: [shape]) != nil {
                    wrong.append("\(drawn) as \(taught)")
                }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.count): \(Set(wrong))")
    }

    @Test func randomScribblesMatchNothing() {
        var random = SeededGenerator(seed: 3)
        let shapes = Drawn.allCases.map { $0.taught(random: &random) }
        let matched = (0..<500).compactMap { _ in ShapeRecognizer.match(scribble(random: &random), in: shapes)?.name }
        #expect(matched.isEmpty, "\(matched)")
    }

    @Test func variantsOfOneShapeCanTeachIt() {
        var random = SeededGenerator(seed: 4)
        for drawn in Drawn.allCases {
            for _ in 0..<30 {
                let samples = (0..<3).map { _ in drawn.variant(random: &random) }
                #expect(ShapeRecognizer.samplesAgree(samples), "\(drawn)")
            }
        }
    }

    @Test func differentLoopsCannotTeachOneShape() {
        var random = SeededGenerator(seed: 10)
        let loops = Drawn.allCases.filter(\.isClosed)
        for first in loops {
            for second in loops where first != second {
                for _ in 0..<20 {
                    let samples = [first.variant(random: &random), second.variant(random: &random)]
                    #expect(!ShapeRecognizer.samplesAgree(samples), "\(first) \(second)")
                }
            }
        }
    }

    @Test func aDrawingIsIdenticalToItself() {
        var random = SeededGenerator(seed: 5)
        let stroke = Drawn.zed.stroke(random: &random)
        #expect(ShapeRecognizer.similarity(stroke, stroke) > 0.999)
    }

    @Test func directionAndWhichWayUpMatter() {
        var random = SeededGenerator(seed: 6)
        let pairs: [(Drawn, Drawn)] = [(.rightwards, .leftwards), (.upwards, .downwards), (.vee, .caret)]
        for (first, second) in pairs {
            let similarity = ShapeRecognizer.similarity(
                first.stroke(random: &random), second.stroke(random: &random))
            #expect(similarity < 0.7, "\(first) \(second) \(similarity)")
        }
        let circle = Drawn.circle.stroke(random: &random)
        #expect(ShapeRecognizer.similarity(circle, circle.reversed()) < ShapeRecognizer.closedThreshold)
    }

    @Test func aClosedShapeCanBeBegunAnywhere() {
        var random = SeededGenerator(seed: 7)
        for drawn in Drawn.allCases where drawn.isClosed {
            let similarity = ShapeRecognizer.similarity(
                drawn.stroke(random: &random), drawn.stroke(begin: 0.37, random: &random))
            #expect(similarity > 0.93, "\(drawn) \(similarity)")
        }
    }

    @Test func shortOrSparseStrokesAreNotUsable() {
        let line = (0..<8).map { PadPoint(x: Double($0) * 3, y: 0) }
        #expect(ShapeRecognizer.isUsable(line))
        #expect(!ShapeRecognizer.isUsable(Array(line.prefix(7))))
        #expect(!ShapeRecognizer.isUsable(line.map { PadPoint(x: $0.x / 2, y: 0) }))
    }

    @Test func anUnusableStrokeAndADisabledShapeNeverMatch() {
        var random = SeededGenerator(seed: 8)
        var shape = Drawn.zed.taught(random: &random)
        #expect(ShapeRecognizer.match(shape.samples[0], in: [shape]) == shape)
        #expect(ShapeRecognizer.match(Array(shape.samples[0].prefix(5)), in: [shape]) == nil)
        shape.isEnabled = false
        #expect(ShapeRecognizer.match(shape.samples[0], in: [shape]) == nil)
    }

    @Test func twoShapesThatAreTheSameMatchNeither() {
        var random = SeededGenerator(seed: 9)
        let shape = Drawn.ell.taught(random: &random)
        let twin = TaughtShape(name: "twin", samples: shape.samples, action: .none)
        #expect(ShapeRecognizer.match(shape.samples[0], in: [shape, twin]) == nil)
    }

    @Test func degenerateInputGivesZeroRatherThanNonsense() {
        let dot = PadPoint(x: 5, y: 5)
        let line = [PadPoint(x: 0, y: 0), PadPoint(x: 30, y: 0)]
        for stroke in [[], [dot], Array(repeating: dot, count: 20), [PadPoint(x: .nan, y: 0), dot]] {
            #expect(ShapeRecognizer.similarity(stroke, line) == 0)
            #expect(ShapeRecognizer.similarity(stroke, stroke) == 0)
            #expect(!ShapeRecognizer.isUsable(stroke))
        }
        #expect(!ShapeRecognizer.samplesAgree([]))
        #expect(!ShapeRecognizer.samplesAgree([[dot]]))
        #expect(ShapeRecognizer.samplesAgree([(0..<10).map { PadPoint(x: Double($0) * 3, y: 0) }]))
    }
}
