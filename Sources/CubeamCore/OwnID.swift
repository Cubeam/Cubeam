/// What macOS knows this app by.
public enum OwnID {
    /// For a program that runs without its bundle, as tests do.
    public static let app = "uz.chinni.app"
    /// The menu bar, the daily look, trial copies: all of them begin like this.
    static let families = ["uz.cubeam.", "uz.chinni."]
    public static func isOwn(_ id: String) -> Bool { families.contains { id.lowercased().hasPrefix($0) } }
}
