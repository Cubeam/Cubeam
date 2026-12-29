import Foundation

/// Where programs keep what is not the person's own work. Nothing outside these folders is ever read or judged.
enum OriginPlaces {
    struct Place { let url: URL; let folder: String; let isHidden: Bool }

    /// Folders of the library whose children are named after the program itself.
    /// Data of other apps. Opening these without Full Disk Access makes macOS ask the person about each, so then only their names are read.
    static func guarded(in w: Workspace) -> [String] { ["Library/Containers/", "Library/Group Containers/", "Library/Daemon Containers/"].map { w.home.path + "/" + $0 } }
    static let named: Set<String> = ["Containers", "Group Containers", "Application Scripts", "Preferences", "ByHost", "Saved Application State", "HTTPStorages", "WebKit", "Cookies", "LaunchAgents", "LaunchDaemons", "PrivilegedHelperTools", "Caches"]
    private static let library = ["Application Support", "Caches", "HTTPStorages", "WebKit", "Containers", "Group Containers", "Application Scripts", "Preferences", "Preferences/ByHost",
                                  "Saved Application State", "Logs", "Logs/DiagnosticReports", "Cookies", "LaunchAgents", "Internet Plug-Ins", "QuickLook", "PreferencePanes", "Services", "Input Methods",
                                  "Screen Savers", "ColorPickers", "Spotlight", "Audio/Plug-Ins/HAL", "Audio/Plug-Ins/Components", "Audio/Plug-Ins/VST", "Audio/Plug-Ins/VST3", "Autosave Information"]
    private static let common = ["Application Support", "Caches", "Preferences", "Logs", "LaunchAgents", "LaunchDaemons", "PrivilegedHelperTools", "Extensions", "Frameworks", "Internet Plug-Ins", "QuickLook",
                                 "PreferencePanes", "Screen Savers", "Audio/Plug-Ins/HAL", "Audio/Plug-Ins/Components", "Audio/Plug-Ins/VST", "Audio/Plug-Ins/VST3", "Logs/DiagnosticReports"]

    static func all(in w: Workspace, isLive: Bool) -> [Place] {
        var all = library.map { Place(url: w.library.appending(path: $0), folder: ($0 as NSString).lastPathComponent, isHidden: false) }
        all.append(Place(url: w.library, folder: "Library", isHidden: false))
        all.append(Place(url: w.home, folder: "home", isHidden: true))
        all += [".config", ".cache", ".local/share", ".local/state"].map { Place(url: w.home.appending(path: $0), folder: $0, isHidden: false) }
        // Where programs leave a note in a browser's folder: each note is about its own program, not about the browser.
        let support = w.library.appending(path: "Application Support").path
        for a in (try? FileManager.default.contentsOfDirectory(atPath: support)) ?? [] {
            for b in [""] + ((try? FileManager.default.contentsOfDirectory(atPath: support + "/" + a)) ?? []).map({ "/" + $0 }) where !a.hasPrefix("com.apple.") {
                let notes = support + "/" + a + b + "/NativeMessagingHosts"
                if FileManager.default.fileExists(atPath: notes) { all.append(Place(url: URL(filePath: notes), folder: "NativeMessagingHosts", isHidden: false)) }
            }
        }
        let recent = support + "/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments"
        all.append(Place(url: URL(filePath: recent), folder: "Recent", isHidden: false))
        guard isLive else { return all }
        all.append(Place(url: URL(filePath: "/Library"), folder: "Shared library", isHidden: false))
        all += common.map { Place(url: URL(filePath: "/Library/\($0)"), folder: ($0 as NSString).lastPathComponent, isHidden: false) }
        all.append(Place(url: URL(filePath: "/Users/Shared"), folder: "Shared", isHidden: false))
        for name in [_CS_DARWIN_USER_CACHE_DIR, _CS_DARWIN_USER_TEMP_DIR] {
            var buffer = [CChar](repeating: 0, count: 1024)
            guard confstr(name, &buffer, buffer.count) > 0 else { continue }
            let url = Workspace.real(URL(filePath: String(cString: buffer)))
            all.append(Place(url: url, folder: name == _CS_DARWIN_USER_CACHE_DIR ? "C" : "T", isHidden: false))
            // Beside the two lies a third, for which macOS has no name.
            if name == _CS_DARWIN_USER_TEMP_DIR { all.append(Place(url: url.deletingLastPathComponent().appending(path: "X"), folder: "X", isHidden: false)) }
        }
        return all
    }

    /// Children of the library that macOS made itself, and folders whose children are units on their own.
    static let ofSystem: Set<String> = ["Accessibility", "Accounts", "Application Scripts", "Application Support", "Assistant", "Assistants", "Audio", "Autosave Information", "Biome", "Caches", "Calendars", "CloudStorage", "ColorPickers", "Colors",
        "Compositions", "Contacts", "ContainerManager", "Containers", "Cookies", "CoreFollowUp", "Daemon Containers", "DataDeliveryServices", "Developer", "DoNotDisturb", "DuetExpertCenter", "Favorites", "FileProvider", "Finance", "FinanceBackup", "FontCollections",
        "Fonts", "FrontBoard", "GameKit", "Group Containers", "HTTPStorages", "HomeKit", "IdentityServices", "Input Methods", "IntelligencePlatform", "Intents", "Internet Plug-Ins", "Keyboard", "Keyboard Layouts", "KeyboardServices", "Keychains", "LanguageModeling",
        "LaunchAgents", "LockdownMode", "Logs", "Mail", "MediaAnalysis", "Messages", "Metadata", "Mobile Documents", "News", "PPM", "Passes", "PersonalizationPortrait", "Photos", "PreferencePanes", "Preferences", "Printers", "PrivateCloudCompute", "QuickLook", "Reminders",
        "ResponseKit", "Safari", "SafariSafeBrowsing", "Saved Application State", "Screen Savers", "ScreenRecordings", "Services", "Sharing", "Shortcuts", "Sounds", "Spelling", "Spotlight", "Staging", "StatusKit", "Stickers", "Suggestions", "SyncedPreferences", "Translation", "Trial",
        "UnifiedAssetFramework", "Weather", "WebKit", "homeenergyd", "studentd"]
    /// The same for the library all people of this Mac share.
    static let ofSharedSystem: Set<String> = ["Apple", "Application Support", "Audio", "AutoBugCapture", "Bluetooth", "Caches", "Catacomb", "ColorPickers", "ColorSync", "Components", "Compositions", "ContainerManager", "Contextual Menu Items", "CoreAnalytics", "CoreMediaIO", "Developer",
        "Desktop Pictures", "DirectoryServices", "Documentation", "DriverExtensions", "Extensions", "Filesystems", "Fonts", "Frameworks", "GPUBundles", "Graphics", "Image Capture", "Input Methods", "InstallerSandboxes", "Internet Plug-Ins", "Java", "KernelCollections", "Keyboard Layouts",
        "Keychains", "LaunchAgents", "LaunchDaemons", "Logs", "Modem Scripts", "MobileDevice", "OSAnalytics", "OpenDirectory", "PDF Services", "Perl", "PreferencePanes", "Preferences", "Printers", "PrivilegedHelperTools", "Python", "QuickLook", "QuickTime", "Receipts", "Ruby", "Sandbox", "Screen Savers",
        "ScriptingAdditions", "Scripts", "Security", "Services", "Speech", "Spotlight", "StagedDriverExtensions", "StagedExtensions", "StartupItems", "SystemExtensions", "SystemMigration", "SystemProfiler", "Tcl", "Trial", "Updates", "User Pictures", "User Template", "Video", "WebServer", "Widgets", "Wallpaper", "Managed Preferences"]
    /// What the shell, Git and ssh of the person themselves keep there.
    static let ofPerson: Set<String> = [".Trash", ".ssh", ".zshrc", ".zprofile", ".zshenv", ".zsh_history", ".zsh_sessions", ".bash_history", ".bash_profile", ".bashrc", ".profile", ".gitconfig", ".viminfo", ".vimrc", ".CFUserTextEncoding", ".DS_Store", ".localized", ".config", ".cache", ".local", ".gnupg", ".netrc", ".tcshrc", ".bash_sessions", ".python_history", ".lesshst"]

    /// Chrome, and every browser made from it, puts a clone of itself there at each start, under its own inner name. When it is not closed in order, the clone stays.
    static func isOwnClone(_ name: String) -> Bool { name.hasSuffix(".code_sign_clone") }

    static func isOfMac(_ name: String) -> Bool { let n = name.lowercased(); return n.hasPrefix("com.apple.") || n.hasPrefix("systemgroup.com.apple.") || n.contains(".com.apple.") }

    /// Something inside a program's place. Never such a folder itself, nothing of macOS, nothing the person keeps in the home folder.
    static func holds(_ url: URL, in w: Workspace) -> Bool {
        all(in: w, isLive: w.trashOverride == nil).contains { place in
            guard SafetyGuard.isInside(url, place.url) else { return false }
            let first = String(url.path.dropFirst(Workspace.real(place.url).path.count + 1).prefix { $0 != "/" })
            switch place.folder {
            case "home": return first.hasPrefix(".") && !ofPerson.contains(first)
            case "Library": return !ofSystem.contains(first)
            case "Shared library": return !ofSharedSystem.contains(first)
            case "X": return isOwnClone(first)
            default: return !first.lowercased().hasPrefix("com.apple.") || InnerName.isOfEngine(first)
            }
        }
    }
}
