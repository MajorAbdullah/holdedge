import HoldEdgeCore
import Foundation

/// How actions, sliders and keys are named and pictured in the display and in Settings.
extension PadAction {
    var title: String {
        switch self {
        case .none: "Nothing"
        case .playPause: "Play/Pause"
        case .nextTrack: "Next"
        case .previousTrack: "Previous"
        case .mute: "Mute"
        case .screenshotArea: "Screenshot"
        case .screenshotScreen: "Whole Screen"
        case .showDesktop: "Show Desktop"
        case .missionControl: "Mission Control"
        case .appWindows: "App Windows"
        case .open(let path):
            FileManager.default.displayName(atPath: path).replacingOccurrences(of: ".app", with: "")
        case .link(let address): URL(string: address)?.host() ?? address
        case .shortcut(let combo): combo.label
        }
    }

    /// The name of an SF Symbol.
    var symbol: String {
        switch self {
        case .none: "circle.dashed"
        case .playPause: "playpause.fill"
        case .nextTrack: "forward.end.fill"
        case .previousTrack: "backward.end.fill"
        case .mute: "speaker.slash.fill"
        case .screenshotArea: "camera.viewfinder"
        case .screenshotScreen: "macwindow"
        case .showDesktop: "menubar.dock.rectangle"
        case .missionControl: "rectangle.3.group"
        case .appWindows: "macwindow.on.rectangle"
        case .open(let path): path.hasSuffix("/Notes.app") ? "note.text" : "arrow.up.forward.app"
        case .link: "link"
        case .shortcut: "command"
        }
    }
}

extension SliderKind {
    var title: String {
        switch self {
        case .off: "Off"
        case .volume: "Volume"
        case .brightness: "Screen brightness"
        case .skip: "Skip through a video"
        }
    }

    var symbol: String {
        switch self {
        case .off: "circle.dashed"
        case .volume: "speaker.wave.2.fill"
        case .brightness: "sun.max.fill"
        case .skip: "forward.fill"
        }
    }
}

extension HoldKey {
    var title: String {
        switch self {
        case .rightCommand: "Right ⌘ Command"
        case .rightOption: "Right ⌥ Option"
        case .rightShift: "Right ⇧ Shift"
        case .leftControl: "Left ⌃ Control"
        }
    }

    /// For the middle of a sentence, as in "Hold Right ⌘ and draw".
    var shortTitle: String {
        switch self {
        case .rightCommand: "Right ⌘"
        case .rightOption: "Right ⌥"
        case .rightShift: "Right ⇧"
        case .leftControl: "Left ⌃"
        }
    }
}
