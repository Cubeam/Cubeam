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
        func read<T: BitwiseCopyable>(_ id: AudioObjectID, _ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope, _ start: T) -> T? {
            var a = AudioObjectPropertyAddress(mSelector: s, mScope: scope, mElement: kAudioObjectPropertyElementMain), value = start, size = UInt32(MemoryLayout<T>.size)
            return AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value) == noErr ? value : nil
        }
        guard let device = read(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal, AudioObjectID(0)), device != 0 else { return true }
        if read(device, kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput, UInt32(0)) == 1 { return true }
        return read(device, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioObjectPropertyScopeOutput, Float32(1)) == 0
    }
}
