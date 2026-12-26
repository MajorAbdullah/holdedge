import AudioToolbox
import CoreAudio

/// The volume of whatever the Mac is playing through right now. The output device is looked up on
/// every call, because it changes when headphones are plugged in or another one is picked.
@MainActor
enum SystemVolume {
    /// From 0 to 1, whether or not muted. Nil for outputs with no volume of their own, such as
    /// most displays.
    static func level() -> Double? {
        guard let (device, found) = volumeControl() else { return nil }
        var address = found
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return nil }
        return Double(value)
    }

    @discardableResult
    static func setLevel(_ level: Double) -> Bool {
        guard let (device, found) = volumeControl() else { return false }
        var address = found
        var value = Float32(level)
        let size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectSetPropertyData(device, &address, 0, nil, size, &value) == noErr
    }

    static var isMuted: Bool {
        guard let (device, found) = muteControl() else { return false }
        var address = found
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr && value != 0
    }

    /// Does nothing on a device that cannot be muted.
    static func setMuted(_ muted: Bool) {
        guard let (device, found) = muteControl() else { return }
        var address = found
        var value: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectSetPropertyData(device, &address, 0, nil, size, &value)
    }

    private static func volumeControl() -> (AudioObjectID, AudioObjectPropertyAddress)? {
        control(kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
    }

    private static func muteControl() -> (AudioObjectID, AudioObjectPropertyAddress)? {
        control(kAudioDevicePropertyMute)
    }

    /// The default output device and the address of one of its controls, if it has that control
    /// and lets it be changed.
    private static func control(
        _ selector: AudioObjectPropertySelector
    ) -> (AudioObjectID, AudioObjectPropertyAddress)? {
        var defaultOutput = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyData(system, &defaultOutput, 0, nil, &size, &device) == noErr,
              device != kAudioObjectUnknown
        else { return nil }

        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
        var isSettable = DarwinBoolean(false)
        guard AudioObjectHasProperty(device, &address),
              AudioObjectIsPropertySettable(device, &address, &isSettable) == noErr,
              isSettable.boolValue
        else { return nil }
        return (device, address)
    }
}
