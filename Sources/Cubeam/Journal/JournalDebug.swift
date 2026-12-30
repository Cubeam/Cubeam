#if DEBUG
import AppKit
import CubeamCore
import SwiftUI

/// Pictures of the journal, of a Mac that does not exist. No window comes up.
enum JournalDebug {
    /// `CUBEAM_JOURNAL=/folder`: in all three languages.
    static var folder: String? { ProcessInfo.processInfo.environment["CUBEAM_JOURNAL"] }

    static var deeds: [Deed] {
        func ago(_ days: Double, _ hours: Double = 0) -> Date { Calendar.current.startOfDay(for: .now).addingTimeInterval(14.4 * 3600 - days * 86_400 - hours * 3600) }
        func deed(_ act: Deed.Act, _ name: String, _ kind: String?, _ size: Int64?, _ at: Date, _ places: [String]? = nil, _ error: (any Error)? = nil, why: Reason? = nil, app: String? = nil) -> Deed {
            var d = Deed(act, name, kind: kind, size: size, at: at)
            (d.places, d.why, d.app, d.trouble) = (places, why?.rawValue, app, error.map { .init($0) })
            return d.told(by: act == .problem ? .background : .window, "0.26.0")
        }
        var fault = deed(.problem, "", nil, nil, ago(0, 2), nil, CocoaError(.fileReadNoPermission))
        fault.area = .history
        var new = deed(.updated, "0.26.0", nil, nil, ago(6))
        new.details = ["from 0.25.1"]
        var crash = deed(.crashed, "Cubeam", nil, nil, ago(6, 3))
        crash.details = ["1", "EXC_BREAKPOINT SIGTRAP", "Cubeam+182044"]
        func work(_ act: Deed.Act, _ kind: String?, _ count: Int?, _ size: Int64?, _ hours: Double, _ details: [String], _ places: [String]? = nil, _ name: String = "") -> Deed {
            var d = deed(act, name, kind, size, ago(0, hours), places)
            (d.count, d.details) = (count, details)
            return d
        }
        let film = ["~/Movies/Toy videosi.mov"], player = ["/Applications/Blackmagic RAW/Blackmagic RAW Player.app", "~/Library/Preferences/com.blackmagic-design.BlackmagicRAWPlayer.plist"]
        return [
            crash, new,
            deed(.frozen, "eski-dokon", "project", 3_400_000_000, ago(4), ["~/Projects/eski-dokon"]),
            deed(.trashed, "Blackmagic RAW Player", "application", 312_000_000, ago(1, 3), player, why: .halfYear, app: "com.blackmagic-design.BlackmagicRAWPlayer"),
            deed(.trashed, "Toy videosi.mov", "largeFile", 8_200_000_000, ago(1, 2), film, why: .untouched),
            deed(.returned, "Toy videosi.mov", "largeFile", 8_200_000_000, ago(1, 1.9), film),
            deed(.erased, "Blackmagic RAW Player", "application", 312_000_000, ago(1, 1), player, app: "com.blackmagic-design.BlackmagicRAWPlayer"),
            fault,
            deed(.closed, "Figma", nil, nil, ago(0, 1.1), app: "com.figma.Desktop"),
            deed(.trashed, "Xcode", "developer", 14_600_000_000, ago(0, 1), ["~/Library/Developer/Xcode/DerivedData"], why: .builds),
            work(.started, nil, nil, nil, 1.3, ["run 4120", "macOS 27.3.0", "MacBookPro18,1", "Apple M1 Pro", "16GB memory", "free 31200MB of 494384MB", "full access given", "language uz"]),
            work(.scanned, "junk", 48, 1_900_000_000, 1.25, ["12s", "unread 3", "POSIX 1 x3", "free 31200MB", "memory 214MB"], ["~/Library/Caches/com.apple.Safari"]),
            work(.cleaned, "junk", 48, 1_900_000_000, 1.2, ["erased 47", "failed 1", "free before 31200MB", "free 33050MB", "memory 240MB"]),
            work(.left, "application", nil, 3_200_000_000, 1.15, ["shared 3200MB"], ["~/Library/Application Support/Steam"], "Steam"),
            work(.hung, nil, nil, nil, 0.95, ["6s", "over", "libsystem_kernel.dylib+17588", "Cubeam+5815776", "free 33050MB", "memory 251MB"]),
            deed(.trashed, "Docker", "application", 2_100_000_000, ago(0, 0.9), ["/Applications/Docker.app"], CocoaError(.fileWriteNoPermission), app: "com.docker.docker"),
        ]
    }

    @MainActor static func draw(into folder: String) -> Never {
        let app = AppModel()
        for (language, look) in Language.allCases.flatMap({ l in ["light", "dark"].map { (l, $0) } }) {
            Language.current = language
            let rows = JournalRow.rows(deeds), text = JournalText(deeds)
            app.feedback.pretend(text, "Docker Savatga tushmadi. Ikki marta urindim.", Feedback.facts(version: "0.26.0", section: Section.apps.title, access: .given))
            let appearance = NSAppearance(named: look == "light" ? .aqua : .darkAqua)!
            func shoot(_ name: String, _ view: some View, _ width: CGFloat) {
                let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: 900), styleMask: [.borderless], backing: .buffered, defer: true)
                window.appearance = appearance
                let host = NSHostingView(rootView: view.environment(app).font(.ui(.body)).toggleStyle(.switch))
                window.contentView = host
                RunLoop.main.run(until: .now + 0.4)
                window.setContentSize(NSSize(width: width, height: host.fittingSize.height))
                RunLoop.main.run(until: .now + 0.5)
                host.layoutSubtreeIfNeeded()
                let size = host.bounds.size
                guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
                rep.size = size
                appearance.performAsCurrentDrawingAppearance { host.cacheDisplay(in: host.bounds, to: rep) }
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(filePath: folder).appending(path: "\(name)-\(language.rawValue)-\(look).png"))
            }
            shoot("jurnal", JournalList(rows: rows, close: {}, clear: {}, send: {}).background(.dialog), 640)
            shoot("jurnal-xatolar", JournalList(rows: rows, close: {}, clear: {}, send: {}, part: .trouble, opened: Set(rows.filter { $0.last.app == "com.docker.docker" }.map(\.id))).background(.dialog), 640)
            shoot("jurnal-ochiq", JournalList(rows: rows, close: {}, clear: {}, send: {}, query: "raw", opened: Set(rows.map(\.id))).background(.dialog), 640)
            shoot("jurnal-texnik", JournalList(rows: rows, close: {}, clear: {}, send: {}, part: .technical, opened: Set(rows.filter { $0.last.act == .cleaned }.map(\.id))).background(.dialog), 640)
            shoot("jurnal-bosh", JournalList(rows: [], close: {}, clear: {}, send: {}).background(.dialog), 640)
            shoot("yuboriladigan", JournalLetter(journal: text) {}.background(.dialog), 600)
            shoot("fikr", FeedbackSheet().background(.dialog), 520)
        }
        exit(0)
    }
}
#endif
