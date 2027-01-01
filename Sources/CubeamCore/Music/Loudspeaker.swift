import AudioToolbox
import Foundation

/// Whether anybody would hear it, and who else is heard.
public enum Loudspeaker {
    /// Whoever else plays something, or listens: then a call is on.
    public static func others() -> Set<pid_t> {
        let me = getpid()
        return Idle.sounding().subtracting([me, ProcessTable.responsible.map { $0(me) } ?? me])
    }
    /// Muted, or turned all the way down. Then the music need not be played at all.
    public static func isSilent() -> Bool {
        guard let device else { return true }
        if read(device, kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput, UInt32(0)) == 1 { return true }
        return read(device, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioObjectPropertyScopeOutput, Float32(1)) == 0
    }
    /// How long a sound that has been sent is still on its way, in seconds: next to nothing within the Mac, and much with headphones without a cable.
    public static func latency() -> Double {
        guard let device, let rate = read(device, kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal, Float64(0)), rate > 0 else { return 0 }
        let own = read(device, kAudioDevicePropertyLatency, kAudioObjectPropertyScopeOutput, UInt32(0)) ?? 0
        // Of several streams this asks for the first, which is the one that plays.
        let stream = read(device, kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput, AudioObjectID(0)).flatMap { read($0, kAudioStreamPropertyLatency, kAudioObjectPropertyScopeGlobal, UInt32(0)) } ?? 0
        return Double(own + stream) / rate
    }

    private static var device: AudioObjectID? { read(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal, AudioObjectID(0)).flatMap { $0 == 0 ? nil : $0 } }
    private static func read<T: BitwiseCopyable>(_ id: AudioObjectID, _ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope, _ start: T) -> T? {
        var a = AudioObjectPropertyAddress(mSelector: s, mScope: scope, mElement: kAudioObjectPropertyElementMain), value = start, size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value) == noErr ? value : nil
    }
}
