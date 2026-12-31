import AppKit
import CubeamCore
import Foundation

/// What the person has said about offers for apps in the Trash. Kept with the main app's own settings, so both programs see the same.
struct LeftStore {
    static let on = "left.on"
    nonisolated(unsafe) private let d: UserDefaults
    init() {
        #if DEBUG
        // A trial has settings of its own: a bare binary would write into those of the real app.
        if let name = ProcessInfo.processInfo.environment["CUBEAM_STORE"], let own = UserDefaults(suiteName: name) { d = own; return }
        #endif
        d = BarControl.isHelper ? UserDefaults(suiteName: BarControl.mainID) ?? .standard : .standard
    }
    var isOn: Bool { get { d.object(forKey: Self.on) as? Bool ?? true } nonmutating set { d.set(newValue, forKey: Self.on) } }
    /// Apps whose things are to stay, by inner name, and which copy that was said of.
    var kept: [String: FileMark] {
        get { d.data(forKey: "left.kept").flatMap { try? JSONDecoder().decode([String: FileMark].self, from: $0) } ?? [:] }
        nonmutating set { d.set(try? JSONEncoder().encode(newValue), forKey: "left.kept") }
    }
}

/// `Cubeam --left <word> json`: the main program works out what an app in the Trash has left, moves it after the app and brings it back, with its own rights and without a window.
enum LeftWords {
    static let argument = "--left"
    enum Word: String { case look, move, back }
    static func cleans(_ words: [String]) -> Bool { words.contains(argument) && !onlyReads(words) }
    static func onlyReads(_ words: [String]) -> Bool { words.contains(argument) && words.contains(Word.look.rawValue) }
    struct Answer: Codable { var look: LeftDesk.Look, pictures: [FileMark: Data] }

    static func answerAndQuit(_ words: [String]) -> Never {
        TreeWalker.forbidCloudDownloads()
        guard let word = words.first.flatMap(Word.init) else { exit(1) }
        let data = Data((words.dropFirst().first ?? "").utf8)
        // The menu bar may be gone before the work is over, and the work goes on without it.
        signal(SIGPIPE, SIG_IGN)
        Task.detached(priority: word == .look ? .utility : .userInitiated) {
            func say(_ v: some Encodable) -> Never {
                try? FileHandle.standardOutput.write(contentsOf: ((try? JSONEncoder().encode(v)) ?? Data()) + [10])
                exit(0)
            }
            func ask<T: Decodable>(_ t: T.Type) -> T { if let v = try? JSONDecoder().decode(t, from: data) { v } else { exit(1) } }
            let desk = LeftDesk(FinishedWords.workspace(), id: BarControl.mainID, fullAccess: AppModel.hasFullAccess(), runningApps: { AppModel.runningApps() }, closing: AppModel.closingHelpers)
            #if DEBUG
            // Only looks and tells, for a trial on a Mac somebody works on.
            if word != .look, ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] == nil { exit(1) }
            #endif
            switch word {
            case .look:
                guard let look = try? await desk.look(ask([ThrownApp].self)) else { exit(1) }
                say(Answer(look: look, pictures: Dictionary(look.offers.compactMap { o in picture(o.app.to).map { (o.app.mark, $0) } }, uniquingKeysWith: { a, _ in a })))
            case .move: say(await desk.move(ask(LeftOrder.self)))
            case .back: say(desk.bringBack(ask([FileMark].self)))
            }
        }
        dispatchMain()
    }
    private static func picture(_ app: String) -> Data? {
        AppPictures.draw(NSWorkspace.shared.icon(forFile: app), LeftView.icon * 2).flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
    }

    /// From the menu bar. nil when the main program did not answer.
    static func ask<T: Decodable>(_ word: Word, _ value: some Encodable, limit: Double) async -> T? {
        guard let data = try? JSONEncoder().encode(value), let answer = await BarControl.ask([argument, word.rawValue, String(decoding: data, as: UTF8.self)], limit: limit) else { return nil }
        return try? JSONDecoder().decode(T.self, from: Data(answer.utf8))
    }
}
