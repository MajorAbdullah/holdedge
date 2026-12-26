import AppKit
import HoldEdgeCore

/// The arithmetic of moving a volume or brightness slider.
struct LevelSteps: Equatable {
    static let size = 0.02

    /// The level last asked for, and what the Mac reported after being asked.
    var asked: Double
    var reported: Double

    static func level(_ level: Double, movedBy steps: Int) -> Double {
        let moved = level + Double(steps) * size
        // The Mac keeps levels as `Float`, so trim the error that would otherwise build up.
        let trimmed = (moved * 10_000).rounded() / 10_000
        return min(max(trimmed, 0), 1)
    }

    /// Where the slider stands, given what the Mac reports now. Some outputs only have coarse
    /// levels and round what they are given; going by their report, a small step would never get
    /// anywhere. So the level asked for holds until something else changes the report.
    static func current(reported: Double, last: LevelSteps?) -> Double {
        guard let last, abs(reported - last.reported) < 0.001 else { return reported }
        return last.asked
    }
}

/// Carries out actions and slider moves on this Mac.
@MainActor
final class ActionRunner: ActionPerforming {
    /// The most arrow keys one move may press, so a fast swipe does not fly through a video.
    static let skipLimit = 5

    private var last: [SliderKind: LevelSteps] = [:]

    func perform(_ action: PadAction) {
        switch action {
        case .none: break
        case .playPause: KeySender.send(MediaKey.playPause)
        case .nextTrack: KeySender.send(MediaKey.next)
        case .previousTrack: KeySender.send(MediaKey.previous)
        case .mute: SystemVolume.setMuted(!SystemVolume.isMuted)
        // macOS takes the picture itself, so the app needs no Screen Recording permission.
        case .screenshotArea: KeySender.send(KeyPress(keyCode: 21, modifiers: [.maskCommand, .maskShift]))
        case .screenshotScreen: KeySender.send(KeyPress(keyCode: 20, modifiers: [.maskCommand, .maskShift]))
        case .showDesktop: tellDock("com.apple.showdesktop.awake")
        case .missionControl: tellDock("com.apple.expose.awake")
        case .appWindows: tellDock("com.apple.expose.front.awake")
        case .open(let path): open(path: path)
        case .link(let address):
            if let url = Self.url(forLink: address), NSWorkspace.shared.open(url) { break }
            NSSound.beep()
        case .shortcut(let combo): KeySender.send(KeyPress(combo))
        }
    }

    func step(_ slider: SliderKind, by steps: Int) -> Double? {
        switch slider {
        case .off:
            return nil
        case .skip:
            let arrow = KeyPress(keyCode: steps > 0 ? KeyPress.rightArrow : KeyPress.leftArrow)
            for _ in 0..<Self.skipCount(steps) { KeySender.send(arrow) }
            return nil
        case .volume:
            guard let reported = SystemVolume.level() else { return nil }
            // As with the keyboard's keys, turning it up also unmutes.
            if steps > 0, SystemVolume.isMuted { SystemVolume.setMuted(false) }
            let target = move(slider, from: reported, by: steps,
                              set: SystemVolume.setLevel, read: SystemVolume.level)
            return SystemVolume.isMuted && target != nil ? 0 : target
        case .brightness:
            guard let reported = ScreenBrightness.level() else { return nil }
            return move(slider, from: reported, by: steps,
                        set: ScreenBrightness.setLevel, read: ScreenBrightness.level)
        }
    }

    func level(of slider: SliderKind) -> Double? {
        let reported: Double?
        switch slider {
        case .off, .skip: return nil
        case .volume:
            reported = SystemVolume.level()
            if reported != nil, SystemVolume.isMuted { return 0 }
        case .brightness:
            reported = ScreenBrightness.level()
        }
        return reported.map { LevelSteps.current(reported: $0, last: last[slider]) }
    }

    private func move(
        _ slider: SliderKind, from reported: Double, by steps: Int,
        set: (Double) -> Bool, read: () -> Double?
    ) -> Double? {
        let current = LevelSteps.current(reported: reported, last: last[slider])
        let target = LevelSteps.level(current, movedBy: steps)
        guard set(target) else { return nil }
        last[slider] = LevelSteps(asked: target, reported: read() ?? target)
        return target
    }

    static func skipCount(_ steps: Int) -> Int {
        Int(min(steps.magnitude, UInt(skipLimit)))
    }

    /// The URL for an address as a person types it, or nil if it is not one that may be opened.
    /// Files are left out: opening one by link could run it.
    static func url(forLink address: String) -> URL? {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(where: \.isWhitespace) else { return nil }

        // A colon followed by a number is a port, as in "localhost:3000", not the end of a scheme.
        let hasScheme = text.range(of: #"^[A-Za-z][A-Za-z0-9+.-]*:"#, options: .regularExpression) != nil
            && text.range(of: #"^[^:/]+:[0-9]+($|[/?#])"#, options: .regularExpression) == nil
        if !hasScheme { text = "https://" + text }

        guard let url = URL(string: text), let scheme = url.scheme?.lowercased() else { return nil }
        switch scheme {
        case "file", "javascript", "data":
            return nil
        case "http", "https":
            guard let host = url.host(), !host.isEmpty else { return nil }
            // Without a scheme, only something that looks like a site counts as one.
            if !hasScheme, !(host.contains(".") || host == "localhost") || url.user() != nil { return nil }
        default:
            guard text.count > scheme.count + 1 else { return nil }
        }
        return url
    }

    private func open(path: String) {
        guard FileManager.default.fileExists(atPath: path) else { return NSSound.beep() }
        let url = URL(fileURLWithPath: path)
        if url.pathExtension.lowercased() == "app" {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        } else if !NSWorkspace.shared.open(url) {
            NSSound.beep()
        }
    }

    /// Asks the Dock for Show Desktop and the like, through a private call. Does nothing if a
    /// future macOS drops it.
    private func tellDock(_ notification: String) {
        typealias Send = @convention(c) (CFString, Int32) -> Int32
        // RTLD_DEFAULT, which Swift does not import.
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CoreDockSendNotification") else { return }
        _ = unsafeBitCast(symbol, to: Send.self)(notification as CFString, 0)
    }
}
