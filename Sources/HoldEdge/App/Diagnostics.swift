import Foundation

/// Switches for trying the app out, set as environment variables.
struct Diagnostics: Sendable {
    /// `HOLDEDGE_DUMP_UI=<directory>` saves a picture of every view there, then quits.
    var uiDumpDirectory: URL?
    /// `HOLDEDGE_LOG=1` prints key, touch and action events as they happen.
    var logsEvents = false

    /// Such a run keeps settings in memory, so it cannot disturb the user's own.
    var isTrial: Bool { uiDumpDirectory != nil || logsEvents }

    static let current: Diagnostics = {
        let environment = ProcessInfo.processInfo.environment
        return Diagnostics(
            uiDumpDirectory: environment["HOLDEDGE_DUMP_UI"].map { URL(fileURLWithPath: $0, isDirectory: true) },
            logsEvents: environment["HOLDEDGE_LOG"] == "1")
    }()

    func log(_ message: @autoclosure () -> String) {
        guard logsEvents else { return }
        print("[HoldEdge] \(message())")
        fflush(stdout)
    }
}
