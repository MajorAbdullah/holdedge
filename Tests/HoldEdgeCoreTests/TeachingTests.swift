import Testing

@testable import HoldEdgeCore

@Suite struct TeachingTests {
    private var random = SeededGenerator(seed: 21)

    @Test mutating func threeAgreeingDrawingsCompleteIt() {
        var teaching = Teaching()
        for count in 1...3 {
            #expect(!teaching.isComplete)
            teaching.add(Drawn.zed.variant(random: &random), existing: [])
            #expect(teaching.samples.count == count)
            #expect(teaching.problem == nil)
        }
        #expect(teaching.isComplete)
        teaching.add(Drawn.zed.variant(random: &random), existing: [])
        #expect(teaching.samples.count == 3)
    }

    @Test mutating func aTinyDrawingIsRefused() {
        var teaching = Teaching()
        teaching.add(Drawn.zed.stroke(size: 4, random: &random), existing: [])
        #expect(teaching.problem == .tooSmall)
        #expect(teaching.samples.isEmpty)
    }

    @Test mutating func aDifferentDrawingIsRefusedAndTheProblemClears() {
        var teaching = Teaching()
        teaching.add(Drawn.zed.variant(random: &random), existing: [])
        teaching.add(Drawn.circle.variant(random: &random), existing: [])
        #expect(teaching.problem == .tooDifferent)
        #expect(teaching.samples.count == 1)
        teaching.add(Drawn.zed.variant(random: &random), existing: [])
        #expect(teaching.problem == nil)
        #expect(teaching.samples.count == 2)
    }

    @Test mutating func aShapeThatIsAlreadyTaughtIsRefused() {
        var teaching = Teaching()
        let existing = [Drawn.vee.taught(random: &random)]
        teaching.add(Drawn.vee.variant(random: &random), existing: existing)
        #expect(teaching.problem == .alreadyTaught(name: "vee"))
        #expect(teaching.samples.isEmpty)
    }

    @Test mutating func startingOverForgetsEverything() {
        var teaching = Teaching()
        teaching.add(Drawn.ell.variant(random: &random), existing: [])
        teaching.add(Drawn.caret.variant(random: &random), existing: [])
        teaching.startOver()
        #expect(teaching == Teaching())
    }
}
