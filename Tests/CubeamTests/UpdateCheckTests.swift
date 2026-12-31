import Foundation
import Testing
@testable import Cubeam

/// "Yangilanişni tekşiriş" has to end in words on the page, however quick or slow the answer is.
@MainActor @Suite struct UpdateCheckTests {
    #if DEBUG
    /// A copy to try things with may only ask this Mac. One that asked the real server was replaced by the real Cubeam.
    @Test(arguments: [("https://cubeam.app/appcast.xml", false), ("http://127.0.0.1:9/appcast.xml", true), ("http://localhost:8000/a.xml", true), ("https://localhost.cubeam.app/a.xml", false), ("", false)])
    func aTrialCopyAsksNobody(_ feed: String, _ may: Bool) { #expect(Updates.mayAsk(feed) == may) }
    @Test func aCopyWithoutAFeedAsksNobody() { #expect(!Updates.mayAsk(nil)) }
    #endif

    /// Both sides of the time a look stays on the page (`Updates.glance`).
    @Test(arguments: [0.02, 1.3]) func saysThatNothingIsNew(_ seconds: Double) async {
        let updates = Updates(), sparkle = PretendSparkle(updates, .nothingNew, after: seconds)
        updates.check()
        #expect(updates.isShown)
        await until { updates.stage == .upToDate }
        await until { sparkle.ended == 1 }
        await rest()
        #expect(updates.stage == .upToDate && updates.isShown)
        #expect(sparkle.looks == 1 && !sparkle.sessionInProgress)
    }

    @Test(arguments: [0.02, 1.3]) func saysWhyTheLookFailed(_ seconds: Double) async {
        let updates = Updates(), sparkle = PretendSparkle(updates, .noInternet, after: seconds)
        updates.check()
        await until { updates.stage.act == .failed }
        await until { sparkle.ended == 1 }
        await rest()
        #expect(updates.stage.act == .failed && updates.isShown)
    }

    /// The app looks by itself when it opens. Sparkle refuses the button meanwhile, and says nothing when that look finds nothing.
    @Test func waitsForTheLookInTheBackground() async {
        let updates = Updates(), sparkle = PretendSparkle(updates, .nothingNew, after: 0.02)
        sparkle.lookInBackground(for: 0.5)
        updates.check()
        #expect(updates.isShown && sparkle.looks == 0)
        await until { updates.stage == .upToDate }
        #expect(updates.stage == .upToDate && updates.isShown && sparkle.looks == 1)
    }

    /// Closed before the answer is on the page: Sparkle still has to hear the word, or it would never look again.
    @Test func canLookAgainAfterACancelledLook() async {
        let updates = Updates(), sparkle = PretendSparkle(updates, .nothingNew, after: 0.02)
        updates.check()
        await until { sparkle.answered == 1 }
        updates.cancel()
        #expect(!updates.isShown)
        await until { sparkle.ended == 1 && updates.stage == .idle }
        #expect(sparkle.ended == 1 && updates.stage == .idle && !updates.isShown)
        updates.check()
        await until { updates.stage == .upToDate }
        #expect(updates.stage == .upToDate && updates.isShown && sparkle.looks == 2)
    }

    /// The answer comes when the page has been closed already: it stays closed, and the next look is a new one.
    @Test func canLookAgainAfterALateAnswer() async {
        let updates = Updates(), sparkle = PretendSparkle(updates, .nothingNew, after: 0.6)
        updates.check()
        updates.cancel()
        await until { sparkle.ended == 1 }
        #expect(sparkle.ended == 1 && !sparkle.sessionInProgress && !updates.isShown)
        updates.check()
        await until { updates.stage == .upToDate && sparkle.ended == 2 }
        #expect(updates.stage == .upToDate && updates.isShown && sparkle.looks == 2)
    }

    /// Longer than the page takes to close and to forget what was on it.
    private func rest() async { try? await Task.sleep(for: .seconds(0.6)) }
    /// A busy Mac takes its time, so this waits for the thing itself. What did not come is told by the check after it.
    /// It counts its own turns and not the clock: another test may hold the main thread for ten seconds on a slow Mac, and in that time the page could not have moved either.
    private func until(_ isSo: () -> Bool) async {
        for _ in 0..<500 where !isSo() { try? await Task.sleep(for: .milliseconds(20)) }
    }
}

/// Keeps the order of Sparkle 2.11 (`SPUUIBasedUpdateDriver`): the answer, the word that it has been read, and in the next moment the end of the session, told to the page as `dismissUpdateInstallation`.
@MainActor private final class PretendSparkle: UpdateSource {
    enum Answer { case nothingNew, noInternet }
    private(set) var sessionInProgress = false
    private(set) var looks = 0, answered = 0, ended = 0
    private weak var page: Updates?
    private let answer: Answer, seconds: Double

    init(_ page: Updates, _ answer: Answer, after seconds: Double) {
        (self.page, self.answer, self.seconds) = (page, answer, seconds)
        page.updater = self
    }

    func checkForUpdates() {
        guard !sessionInProgress else { return }
        sessionInProgress = true
        looks += 1
        Task {
            page?.showUserInitiatedUpdateCheck {}
            try? await Task.sleep(for: .seconds(seconds))
            let read = { [self] in _ = Task { end() } }
            answered += 1
            switch answer {
            case .nothingNew: page?.showUpdateNotFoundWithError(NSError(domain: "SUSparkleErrorDomain", code: 1001), acknowledgement: read)
            case .noInternet: page?.showUpdaterError(NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet), acknowledgement: read)
            }
        }
    }
    /// Nobody is told how such a look ends when there is nothing new.
    func lookInBackground(for seconds: Double) {
        sessionInProgress = true
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            sessionInProgress = false
        }
    }
    private func end() {
        page?.dismissUpdateInstallation()
        sessionInProgress = false
        ended += 1
    }
}
