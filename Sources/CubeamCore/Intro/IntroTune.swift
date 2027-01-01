/// When the tune of the intro begins and when it has to go.
public enum IntroTune {
    /// It is sent this much ahead, so that it begins on time also where the loudspeaker is slow to wake. The tune itself is silent for longer than that.
    public static let lead = 0.3

    /// Where in the tune to begin, and how long from now, so that it is heard with its picture.
    /// `since`: how far the film is, in seconds, and less than nothing before its first picture. `latency`: how long the sound is on its way.
    public static func start(since: Double, latency: Double) -> (at: Double, wait: Double) { (max(0, since + lead) + latency, max(lead, -since)) }

    /// Its close rings on over the home page. It makes room for any other music of the app and for other apps, and is silent where the music is switched off.
    public static func hasToGo(isOn: Bool, isOtherWanted: Bool, isAlone: Bool) -> Bool { !isOn || isOtherWanted || !isAlone }
}
