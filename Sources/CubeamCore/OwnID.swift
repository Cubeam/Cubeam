/// What macOS knows this app by.
public enum OwnID {
    /// For a program that runs without its bundle, as tests do.
    public static let app = "uz.cubeam.app"
    static let family = "uz.cubeam."
    /// The menu bar, the daily look, trial copies: all of them begin like this.
    public static func isOwn(_ id: String) -> Bool { [family, OldName.family].contains { id.lowercased().hasPrefix($0) } }
}

/// Up to 0.23.0 the app had another identifier, and before 0.10.0 another name. Whoever used it then has files and records that carry it.
/// Everything else in the code asks here, so that the old name stands in one place.
public enum OldName {
    public static let app = "Chinni"
    static let family = "uz.chinni."
    /// The one this copy had: "uz.cubeam.app" was "uz.chinni.app". A trial copy finds only what a trial copy has left.
    public static func id(before id: String) -> String? { id.hasPrefix(OwnID.family) ? family + id.dropFirst(OwnID.family.count) : nil }
    /// It holds real projects, so it is never moved.
    static let freezer = "Chinni Muzlatgich"
}
