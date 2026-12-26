import Foundation
import Testing

@testable import HoldEdge

@Suite struct RawTouchTests {
    /// Builds one record the way the trackpad framework lays it out.
    private func record(id: Int32, state: Int32, x: Float, y: Float) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: RawTouch.Layout.stride)
        func write<Value>(_ value: Value, at offset: Int) {
            withUnsafeBytes(of: value) { bytes.replaceSubrange(offset..<offset + $0.count, with: $0) }
        }
        write(id, at: RawTouch.Layout.id)
        write(state, at: RawTouch.Layout.state)
        write(x, at: RawTouch.Layout.x)
        write(y, at: RawTouch.Layout.y)
        return bytes
    }

    private func read(_ records: [[UInt8]]) -> [RawTouch] {
        records.flatMap { $0 }.withUnsafeBytes { RawTouch.read($0.baseAddress, count: records.count) }
    }

    @Test func readsFingersThatArePressing() {
        let touches = read([
            record(id: 1, state: 4, x: 0.25, y: 0.5),
            record(id: 2, state: 3, x: 1.02, y: 0),
        ])
        #expect(touches == [RawTouch(id: 1, x: 0.25, y: 0.5), RawTouch(id: 2, x: 1, y: 0)])
    }

    @Test func leavesOutFingersThatHoverOrLift() {
        #expect(read([2, 5, 6, 7].map { record(id: 1, state: $0, x: 0.5, y: 0.5) }).isEmpty)
    }

    @Test func rejectsRecordsThatMakeNoSense() {
        #expect(read([record(id: 1, state: 4, x: 900, y: 0.5)]).isEmpty)
        #expect(read([record(id: 1, state: 4, x: .nan, y: 0.5)]).isEmpty)
        #expect(RawTouch.read(nil, count: 3).isEmpty)
    }
}
