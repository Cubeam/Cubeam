import Darwin
import Foundation
import Synchronization

/// Notices when the main thread does not come round for seconds, which a person sees as a window that hangs, and writes down for how long and where in the program it was.
/// While nothing happens the main thread rests in its loop, and that is no hang.
public final class HangWatch: Sendable {
    /// Seconds. Shorter ones are felt as slowness and have many causes outside of Cubeam.
    static let least = 3.0, long = 10.0

    /// When the main thread began what it is doing now, in nanoseconds that stand still while the Mac sleeps. Nought while it rests.
    private let since = Atomic<UInt64>(0)
    /// `isSure`: it had lasted long enough when the stack was taken for this to be the place that takes the time.
    private struct Seen { var since: UInt64 = 0, stack: [UInt64] = [], isSure = false, isTold = false }
    private let seen = Mutex(Seen())
    /// One after the other, so that "over" never stands before "still".
    private let words = DispatchQueue(label: "hang.words", qos: .utility)
    private let main: thread_act_t, every: Double, name: Name, journal: Journal, timer: any DispatchSourceTimer & Sendable
    typealias Name = @Sendable ([UInt64]) -> [String]

    @MainActor private static var one: HangWatch?
    /// `every`: how many seconds apart it looks. That only decides whether the place is caught, the length is always known.
    @MainActor public static func begin(_ journal: Journal, every: Double) {
        guard one == nil else { return }
        one = HangWatch(journal, every: every)
    }

    @MainActor init(_ journal: Journal, every: Double, name: @escaping Name = MainStack.names) {
        (self.journal, self.every, self.name, main) = (journal, every, name, mach_thread_self())
        // A Mac hangs when it has too much to do. Then a shared queue may have no thread free until the hang is over, and the place is lost.
        let clock = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "hang", qos: .userInitiated))
        timer = clock
        clock.schedule(deadline: .now() + every, repeating: every, leeway: .milliseconds(Int(every * 400)))
        clock.setEventHandler { @Sendable [weak self] in self?.look() }
        // Drawing is done right before the loop rests, so the end is noted after everybody else and the beginning before.
        for (what, order) in [(CFRunLoopActivity.afterWaiting.rawValue | CFRunLoopActivity.beforeTimers.rawValue, CFIndex.min), (CFRunLoopActivity.beforeWaiting.rawValue | CFRunLoopActivity.exit.rawValue, CFIndex.max)] {
            let observer = CFRunLoopObserverCreateWithHandler(nil, what, true, order) { [weak self] _, activity in self?.turn(rests: activity == .beforeWaiting) }
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        }
        clock.resume()
    }

    static var now: UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }
    private static func seconds(_ from: UInt64) -> Double { from == 0 ? 0 : Double(now &- from) / 1e9 }

    /// On the main thread, some hundred times a second at most: no more than a clock and one number.
    private func turn(rests: Bool) {
        let began = since.exchange(rests ? 0 : Self.now, ordering: .relaxed), length = Self.seconds(began)
        guard length >= Self.least else { return }
        tell(length, seen.withLock { s in s.since == began ? s.stack : nil }, isOver: true)
    }
    /// On another thread, while the main one is still at it.
    private func look() {
        let began = since.load(ordering: .relaxed), length = Self.seconds(began)
        // The timer may be late by 0.4 of its time. Whatever is under way at the last look before `least` could be a hang, and there is no other look.
        guard began != 0, length >= Self.least - every * 1.4 else { return }
        if seen.withLock({ s in s.since != began || !s.isSure }) {
            // Kept as bare addresses. Their names are looked for afterwards: that reads the symbol tables of macOS, and on a Mac that has too much to do the hang was over first.
            let stack = MainStack.addresses(of: main)
            // The main thread has gone on meanwhile, so this is the place of something else.
            guard since.load(ordering: .relaxed) == began else { return }
            seen.withLock { s in
                if s.since != began { s = Seen(since: began) }
                (s.stack, s.isSure) = (stack, length >= Self.least * 0.6)
            }
        }
        // It may never come back, and then nobody else tells of it.
        let tells: [UInt64]? = seen.withLock { s in
            guard s.since == began, !s.isTold, length >= Self.long else { return nil }
            s.isTold = true
            return s.stack
        }
        if let tells { tell(length, tells, isOver: false) }
    }
    /// `stack`: nil when nobody looked while it hung.
    private func tell(_ seconds: Double, _ stack: [UInt64]?, isOver: Bool) {
        let at = Date.now
        words.async { [journal, name] in
            let frames = stack.map(name) ?? []
            journal.hung(seconds, frames.isEmpty ? ["place unknown: \(stack == nil ? "seen too late" : "not readable")"] : frames, isOver: isOver, at: at)
        }
    }
}

extension Journal {
    func hung(_ seconds: Double, _ frames: [String], isOver: Bool, at: Date) {
        var d = Deed(.hung, at: at)
        d.details = ["\(Int(seconds.rounded()))s", isOver ? "over" : "still"] + frames + moment()
        write(d)
    }
}

/// Where another thread of this program is, without stopping it. What it reads may change meanwhile, so every step goes through the kernel, which answers with an error where a pointer would crash.
enum MainStack {
    static let most = 200

    static func addresses(of thread: thread_act_t) -> [UInt64] {
        #if arch(arm64)
        var state = arm_thread_state64_t(), count = mach_msg_type_number_t(MemoryLayout<arm_thread_state64_t>.size / MemoryLayout<natural_t>.size)
        let ok = withUnsafeMutablePointer(to: &state) { $0.withMemoryRebound(to: natural_t.self, capacity: Int(count)) { thread_get_state(thread, ARM_THREAD_STATE64, $0, &count) } }
        guard ok == KERN_SUCCESS else { return [] }
        var all = [state.__pc, state.__lr], at = state.__fp
        while all.count < most, at != 0, at & 7 == 0 {
            var pair: (UInt64, UInt64) = (0, 0), got: vm_size_t = 0
            let read = withUnsafeMutablePointer(to: &pair) { vm_read_overwrite(mach_task_self_, vm_address_t(at), 16, vm_address_t(UInt(bitPattern: $0)), &got) }
            guard read == KERN_SUCCESS, got == 16, pair.0 > at || pair.0 == 0 else { break }
            all.append(pair.1)
            at = pair.0
        }
        return all
        #else
        return []
        #endif
    }
    /// Slow beside the taking: some milliseconds, and seconds when macOS has to fetch its symbol tables from a busy disk.
    @Sendable static func names(_ addresses: [UInt64]) -> [String] { JournalFrames.pick(addresses.compactMap(name)) }
    /// "Cubeam+182044", as in a crash report. The upper bits of an address may hold a signature.
    private static func name(_ address: UInt64) -> String? {
        var info = Dl_info()
        guard let at = UnsafeRawPointer(bitPattern: UInt(address & 0x7FFF_FFFF_FFFF)), dladdr(at, &info) != 0, let file = info.dli_fname, let base = info.dli_fbase else { return nil }
        let image = String(cString: file).split(separator: "/").last.map(String.init) ?? ""
        return Journal.isWord(image) ? "\(image)+\(UInt(bitPattern: at) - UInt(bitPattern: base))" : nil
    }
}

/// Of a long stack only what helps: where it ended, and what of Cubeam's own stands beneath the many frames of macOS.
enum JournalFrames {
    static func pick(_ all: [String]) -> [String] {
        let top = Array(all.prefix(5))
        return top + all.dropFirst(5).filter { $0.hasPrefix("Cubeam") }.prefix(9)
    }
}
