import CubeamCore
import Sparkle
import SwiftUI

/// What is asked of Sparkle. In the tests something else stands in for it.
@MainActor protocol UpdateSource: AnyObject {
    var sessionInProgress: Bool { get }
    func checkForUpdates()
}
extension SPUUpdater: UpdateSource {}

/// Looks for a new version when the app opens. Nothing is downloaded until the person agrees.
/// Sparkle does the checking, the signature and the swap; this class only turns its steps into something to show.
@MainActor @Observable
final class Updates: NSObject {
    enum Stage: Equatable {
        case idle, checking, upToDate, available, downloading, verifying, waiting, installing, failed(Trouble)

        /// What the cube does meanwhile.
        var act: NewsShow.Stage {
            switch self {
            case .idle, .upToDate, .available: .news
            case .checking: .looking
            case .downloading: .loading
            case .verifying: .checking
            case .waiting: .waiting
            case .installing: .installing
            case .failed: .failed
            }
        }
        /// Only its own button leads away from the page now.
        var isHolding: Bool { [.downloading, .verifying, .installing].contains(self) }
    }
    struct Trouble: Equatable {
        let title: String, why: String
        var canRetry = true
    }

    private(set) var stage = Stage.idle {
        didSet {
            guard stage != oldValue else { return }
            since = Self.now
            news.enter(stage.act)
        }
    }
    private(set) var version = ""
    /// Bytes, as the list of versions promises.
    private(set) var size: Int64 = 0
    /// The page of the new version lies over all the others.
    private(set) var isShown = false
    /// The version this one has just taken the place of an older one with. Said once.
    var arrived: String?
    @ObservationIgnored let news = CubeNews()
    /// Restarting must never cut a clean-up short.
    @ObservationIgnored var isAppBusy: () -> Bool = { false }
    /// The home page comes beneath this one, unseen, to be there when it closes.
    @ObservationIgnored var settle: () -> Void = {}
    @ObservationIgnored private var isSettling = false

    @ObservationIgnored var updater: (any UpdateSource)?
    @ObservationIgnored private var answer: ((SPUUserUpdateChoice) -> Void)?
    @ObservationIgnored private var stop: (() -> Void)?
    /// They have agreed already, and Sparkle has to look for the same version once more before it loads it again.
    @ObservationIgnored private var hasAgreed = false
    @ObservationIgnored private var since = now
    /// Changes thousands of times a second, so the page looks at it a few times a second instead of following it.
    @ObservationIgnored private(set) var pace = DownloadPace(at: now)
    private var notes: [Language: [String]] = [:]
    /// Goes on while the clock on the wall is being set.
    static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    /// The version whose news have been played, and the one that was open last.
    private static let told = "update.told", last = "update.last"
    /// The light goes through the cube once in this time. A stage that is over sooner would only flash.
    private static let glance = 0.95

    static var current: String { version }
    /// Also for the works without a window.
    nonisolated static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.3.0" }
    var isWaiting: Bool { stage == .available }
    var lines: [NewsLine] { NewsLine.list(notes[Language.current] ?? notes[.uz] ?? []) }

    override init() {
        super.init()
        news.done = { [weak self] in self?.pace.done ?? 0 }
    }

    /// `isNew`: whoever opens the app for the first time has nothing to be told about.
    func start(isNew: Bool = false) {
        // A bare debug binary, or a build made without the public key, has nothing to update from.
        guard updater == nil, let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String, !key.isEmpty else { return }
        #if DEBUG
        guard Self.mayAsk(Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String) else { return }
        #endif
        let d = UserDefaults.standard
        if d.string(forKey: Self.last) != Self.current {
            if !isNew { arrived = Self.current; Journal.came(Self.current, after: d.string(forKey: Self.last)) }
            d.set(Self.current, forKey: Self.last)
        }
        let updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: nil)
        updater.userAgentString = "Cubeam/\(Self.current)"
        do { try updater.start() } catch { return Journal.problem(.updater, error) }
        self.updater = updater
        if updater.automaticallyChecksForUpdates { updater.checkForUpdatesInBackground() }
    }

    var canCheck: Bool { updater != nil }

    /// Only one thing changes at once: together with another page beneath it, SwiftUI now and then keeps the old page on the screen.
    func open() {
        guard !isShown else { return }
        tell()
        withAnimation(.easeInOut(duration: 0.35)) { isShown = true }
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            guard isShown else { return }
            isSettling = true
            settle()
            isSettling = false
        }
    }
    /// The jokes play by themselves once for every version. After that a row plays its own when it is pointed at.
    private func tell() {
        guard stage == .available else { return }
        news.begin(lines.map { $0.who?.act }, plays: isPretending || UserDefaults.standard.string(forKey: Self.told) != version)
        if !isPretending { UserDefaults.standard.set(version, forKey: Self.told) }
    }

    func check() {
        open()
        if [.idle, .upToDate].contains(stage) { look() }
    }
    /// Sparkle looks once at a time and refuses a second look without a word, so one under way in the background is waited for.
    private func look() {
        guard let updater else { return }
        stage = .checking
        // Something has gone wrong without an error: the page would go on looking for ever.
        Task {
            try? await Task.sleep(for: .seconds(60))
            if isShown, stage == .checking, Self.now - since >= 59 { Journal.problem(.updater, code: "updater.noAnswer", words: tr("Javob kelmadi")) }
        }
        guard updater.sessionInProgress else { return updater.checkForUpdates() }
        Task {
            while isShown, stage == .checking, updater.sessionInProgress { try? await Task.sleep(for: .milliseconds(100)) }
            if isShown, stage == .checking { updater.checkForUpdates() }
        }
    }
    func install() {
        pace = DownloadPace(total: size, at: Self.now)
        stage = .downloading
        guard let answer else { return askAgain() }
        self.answer = nil
        answer(.install)
    }
    /// After a failure, for the same thing once more.
    func retry() {
        guard version.isEmpty else { return install() }
        stage = .idle
        check()
    }
    /// The download stops, and the news are there again.
    func cancel() {
        guard stage == .downloading else { return close() }
        hasAgreed = false
        stage = .available
        stop?()
        stop = nil
    }
    /// Closes the page. A found version stays in the corner of the home page.
    func close() {
        guard isShown, !stage.isHolding else { return }
        withAnimation(.easeInOut(duration: 0.35)) { isShown = false }
        let was = stage
        guard ![.available, .waiting].contains(was) else { return }
        stop?()
        stop = nil
        // The words fade out as they are.
        Task {
            try? await Task.sleep(for: .seconds(0.3))
            if stage == was, !isShown { stage = version.isEmpty || was == .checking && answer == nil ? .idle : .available }
        }
    }
    /// The person has gone to another page.
    func leave() { if !isSettling { close() } }

    /// Sparkle ends its session with a failure or a cancelled download, so a second try begins with a new one.
    private func askAgain() {
        #if DEBUG
        if isPretending { return pretendLoading() }
        #endif
        hasAgreed = true
        Task {
            for _ in 0..<50 where updater?.sessionInProgress == true { try? await Task.sleep(for: .milliseconds(100)) }
            guard hasAgreed, stage == .downloading else { return }
            guard let updater, !updater.sessionInProgress else {
                hasAgreed = false
                return stage = .failed(Trouble(title: tr("Yangilaş bajarilmadi"), why: tr("Yangi versiya örnatilmadi. Keyinroq qayta urinib köring")))
            }
            updater.checkForUpdates()
        }
    }
    /// What a look for a new version has come to. The look itself stays long enough to be seen.
    /// `read` tells Sparkle that the answer is on the page. It ends the session at that word, and a session that ends during the look closes the page.
    private func find(_ next: Stage, read: @escaping () -> Void = {}) {
        let left = isShown && stage == .checking ? Self.glance - (Self.now - since) : 0
        guard left > 0 else {
            stage = next
            if isShown { tell() }
            return read()
        }
        Task {
            try? await Task.sleep(for: .seconds(left))
            if isShown, stage == .checking {
                stage = next
                tell()
            }
            read()
        }
    }

    private static func explain(_ error: Error, whileLooking: Bool) -> Trouble {
        let e = error as NSError, title = tr("Yangilaş bajarilmadi")
        if e.isLostConnection { return Trouble(title: whileLooking ? title : tr("Yangi versiya yuklanmadi"), why: tr("Internet aloqasi uzildi")) }
        guard e.domain == SUSparkleErrorDomain else { return Trouble(title: title, why: tr("Yangi versiya örnatilmadi. Keyinroq qayta urinib köring")) }
        // A file that is not signed rightly is told as a failure to install, with the reason deep inside.
        var root = e
        while let inner = root.userInfo[NSUnderlyingErrorKey] as? NSError, inner.domain == SUSparkleErrorDomain { root = inner }
        switch Int32(root.code) {
        case 1003, 1005, 4001, 4012: return Trouble(title: title, why: tr("Yangilaş uçun Cubeamʼni Applications papkasiga köçiriş kerak"), canRetry: false)
        case 1000, 1002, 2001: return Trouble(title: title, why: tr("Yangi versiyani yuklab bölmadi. Keyinroq qayta urinib köring"))
        case 3000, 3001, 3002: return Trouble(title: title, why: tr("Yuklangan fayl imzosi tasdiqlanmadi. Yangi versiya örnatilmadi"))
        default: return Trouble(title: title, why: tr("Yangi versiya örnatilmadi. Keyinroq qayta urinib köring"))
        }
    }

    #if DEBUG
    /// A test build that found a version on our server became the real app, id and all, and took over the person's menu bar. So it asks only a server of the test's own, on this Mac.
    static func mayAsk(_ feed: String?) -> Bool { feed.flatMap(URL.init(string:))?.host().map { ["localhost", "127.0.0.1"].contains($0) } ?? false }

    @ObservationIgnored private var isPretending = false
    /// What the next pretended download meets.
    @ObservationIgnored private var losesInternet = false

    /// `CUBEAM_UPDATE=available` shows a stage without a server. `lost` loses the internet half-way, and the second try goes through.
    func pretend(_ name: String) {
        guard name != "install" else { return }
        // The button itself, with a feed of its own: whatever the answer is, it has to stay on the page.
        if name == "check" { Task { while !canCheck { try? await Task.sleep(for: .milliseconds(50)) }; check() }; return }
        if name == "installed" { return arrived = "0.4.0" }
        isPretending = true
        version = "0.4.0"
        var said = ["Disk tölib borayotganini oldindan aytadi", "Katta fayllar röyxati ikki barobar tez oçiladi", "Kiçik xatolar tuzatildi"]
        // `CUBEAM_NOTES=docs/releases/0.6.0` shows what the next version will really say.
        if let file = ProcessInfo.processInfo.environment["CUBEAM_NOTES"], let text = try? String(contentsOfFile: file + (Language.current == .uz ? "" : ".\(Language.current.rawValue)") + ".txt", encoding: .utf8) {
            version = (file as NSString).lastPathComponent
            said = Self.split(text)
        }
        notes = [Language.current: said]
        size = 25_100_000
        losesInternet = name == "lost"
        guard !["downloading", "silent", "lost"].contains(name) else {
            stage = .available
            open()
            Task { try? await Task.sleep(for: .seconds(1)); install() }
            return
        }
        stage = switch name {
        case "checking": .checking
        case "verifying": .verifying
        case "waiting": .waiting
        case "installing": .installing
        case "uptodate": .upToDate
        case "failed": .failed(Trouble(title: tr("Yangi versiya yuklanmadi"), why: tr("Internet aloqasi uzildi")))
        case "misplaced": Self.failed(1003)
        default: .available
        }
        if name != "note" { open() }
    }
    private static func failed(_ code: Int) -> Stage { .failed(explain(NSError(domain: SUSparkleErrorDomain, code: code), whileLooking: false)) }
    private func pretendLoading() {
        let isSilent = ProcessInfo.processInfo.environment["CUBEAM_UPDATE"] == "silent"
        Task {
            try? await Task.sleep(for: .seconds(0.5))
            while pace.received < size, stage == .downloading {
                try? await Task.sleep(for: .seconds(0.05))
                if isSilent, pace.received > size / 3 { return }
                pace.add(min(size - pace.received, .random(in: 160_000...360_000)), at: Self.now)
                if losesInternet, pace.received > size * 62 / 100 {
                    losesInternet = false
                    return stage = .failed(Trouble(title: tr("Yangi versiya yuklanmadi"), why: tr("Internet aloqasi uzildi")))
                }
            }
            guard stage == .downloading else { return }
            stage = .verifying
            try? await Task.sleep(for: .seconds(1.9))
            stage = .installing
            try? await Task.sleep(for: .seconds(Double(NewsShow.turned) + 0.4))
            arrived = version
            isShown = false
        }
    }
    #else
    private var isPretending: Bool { false }
    #endif

    private static func split(_ text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "-• ").union(.whitespaces)) }.filter { !$0.isEmpty }
    }
}

extension Updates: SPUUserDriver {
    // Info.plist already answers this, so Sparkle does not ask.
    func show(_ request: SPUUpdatePermissionRequest) async -> SUUpdatePermissionResponse {
        SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false)
    }
    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        stop = cancellation
        if !hasAgreed { stage = .checking }
    }
    func showUpdateFound(with item: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        stop = nil
        // Agreed was to the version whose news they have read, not to a newer one that has come out since.
        let goesOn = hasAgreed && stage == .downloading && item.displayVersionString == version
        hasAgreed = false
        version = item.displayVersionString
        size = Int64(clamping: item.contentLength)
        // Uzbek is the ordinary description, which versions before the languages also show.
        notes = [.uz: Self.split(item.itemDescription ?? "")]
        for l in [Language.ru, .en] { if let said = item.propertiesDictionary["notes-\(l.rawValue)"] as? String { notes[l] = Self.split(said) } }
        if goesOn { return reply(.install) }
        answer = reply
        find(.available)
        #if DEBUG
        // The update test has nobody to press the button.
        if ProcessInfo.processInfo.environment["CUBEAM_UPDATE"] == "install" {
            open()
            Task { try? await Task.sleep(for: .seconds(1.5)); install() }
        }
        #endif
    }
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: Error) {}
    func showUpdateNotFoundWithError(_ error: Error, acknowledgement: @escaping () -> Void) {
        (stop, hasAgreed) = (nil, false)
        find(.upToDate, read: acknowledgement)
    }
    func showUpdaterError(_ error: Error, acknowledgement: @escaping () -> Void) {
        (stop, hasAgreed) = (nil, false)
        Journal.problem(.updater, error)
        find(.failed(Self.explain(error, whileLooking: stage == .checking)), read: acknowledgement)
        open()
    }
    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        // Cancelled in the moment before Sparkle could be told so.
        guard stage == .downloading else { return cancellation() }
        stop = cancellation
        pace = DownloadPace(total: size, at: Self.now)
    }
    func showDownloadDidReceiveExpectedContentLength(_ length: UInt64) { pace.expect(Int64(clamping: length)) }
    func showDownloadDidReceiveData(ofLength length: UInt64) { pace.add(Int64(clamping: length), at: Self.now) }
    func showDownloadDidStartExtractingUpdate() {
        stop = nil
        stage = .verifying
    }
    func showExtractionReceivedProgress(_ progress: Double) {}
    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        Task {
            try? await Task.sleep(for: .seconds(max(0, Self.glance - (Self.now - since))))
            // Said aloud, or the page would look stuck.
            while isAppBusy() {
                if stage != .waiting { stage = .waiting }
                try? await Task.sleep(for: .seconds(0.5))
            }
            stage = .installing
            open()
            // The cube shuts and turns once.
            try? await Task.sleep(for: .seconds(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1.2 : Double(NewsShow.turned) + 0.2))
            // macOS refuses to quit an app while a sheet is open.
            while isAppBusy() || NSApp.windows.contains(where: { $0.attachedSheet != nil }) { try? await Task.sleep(for: .seconds(0.5)) }
            reply(.install)
        }
    }
    func showInstallingUpdate(withApplicationTerminated terminated: Bool, retryTerminatingApplication retry: @escaping () -> Void) {}
    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }
    func showUpdateInFocus() { open() }
    func dismissUpdateInstallation() {
        answer = nil
        stop = nil
        switch stage {
        // Still being read, or already being asked for again.
        case .idle, .upToDate, .failed, .available: break
        case .downloading where hasAgreed: break
        // A look that was called off closes the page by itself.
        case .checking: if isShown { close() } else { stage = .idle }
        // The question for the password was called off, say: the version is still there to be had.
        case .downloading, .verifying, .waiting, .installing: stage = .available
        }
    }
}

// MARK: Views

/// The quiet notice in the sidebar.
struct UpdateNote: View {
    let version: String
    let open: () -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var hovering = false

    var body: some View {
        let mark = Palette.mark(scheme)
        Button(action: open) {
            VStack(alignment: .leading, spacing: 3) {
                Text(tr("Cubeam \(version)")).font(.ui(.note, .semibold)).foregroundStyle(mark)
                Text(tr("Yangi versiya mavjud"))
                    .font(.ui(.small))
                    .foregroundStyle(.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(mark.opacity(hovering ? 0.16 : 0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .padding(.bottom, 10)
    }
}

/// The same thin line as the disk meter. Without a value it shimmers.
struct ProgressLine: View {
    let done: Double?
    /// It is told so often that it goes evenly by itself. Moved on top of that it was empty for a moment while the window was pulled larger.
    var isEven = false
    /// What is done grows no more for a moment and the work goes on: a light runs along it, and its length stays what it is.
    var isFinishing = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(.primary.opacity(0.10))
                .overlay(alignment: .leading) {
                    if let done {
                        Capsule().fill(Palette.mark(scheme)).overlay { if isFinishing, !still { gleam(geo.size.width * done) } }.clipShape(Capsule()).frame(width: geo.size.width * done)
                            .animation(isEven ? nil : .easeOut(duration: 0.25), value: done)
                    } else {
                        TimelineView(.animation(paused: still)) { t in
                            let x = still ? 0.5 : (sin(t.date.timeIntervalSinceReferenceDate * 2.4) + 1) / 2
                            Capsule().fill(Palette.mark(scheme)).frame(width: geo.size.width * 0.28)
                                .offset(x: geo.size.width * 0.72 * x)
                        }
                    }
                }
                .clipShape(Capsule())
        }
        .frame(height: 5)
        // One of macOS, which has a role and tells its share by itself.
        .accessibilityRepresentation { if let done { ProgressView(value: min(1, max(0, done))) } else { ProgressView().accessibilityLabel(tr("Kuting")) } }
    }
    private func gleam(_ wide: CGFloat) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { t in
            let x = (t.date.timeIntervalSinceReferenceDate / 1.6).truncatingRemainder(dividingBy: 1), own: CGFloat = 70
            LinearGradient(colors: [.white.opacity(0), .white.opacity(scheme == .dark ? 0.55 : 0.28), .white.opacity(0)], startPoint: .leading, endPoint: .trailing)
                .frame(width: own).offset(x: (wide + own) * x - (wide + own) / 2)
        }
    }
}
