import Foundation
import Network

/// Why the internet does not answer: the first link of the chain that is silent.
public enum Outage: Sendable, Equatable {
    /// No Wi-Fi and no cable.
    case link
    /// Joined, but the router does not answer.
    case router
    /// The router answers, and nothing beyond it does.
    case provider
    /// It is not known who.
    case unknown

    /// nil while the internet works.
    public static func check(_ n: NetworkState) async -> Outage? {
        guard n.link != .none else { return .link }
        if await answers("captive.apple.com", 80) { return nil }
        // One address may be down by itself.
        if await answers("www.apple.com", 443) { return nil }
        // What goes through a tunnel does not say who is silent.
        guard !n.hasTunnel, let router = n.router else { return .unknown }
        // The tries above went by the router, so macOS has just asked for it itself.
        guard let table = await neighbours() else { return .unknown }
        guard let isThere = Self.answers(router, in: table) else { return .unknown }
        guard isThere else { return .router }
        // Names may be all that is missing.
        return await answers("1.1.1.1", 443) ? .unknown : .provider
    }

    /// macOS writes down when it last heard each neighbour. Asking the router itself would need a permission.
    private static func neighbours() async -> String? {
        await withCheckedContinuation { c in DispatchQueue.global(qos: .userInitiated).async { c.resume(returning: Shell.run("/usr/sbin/arp", ["-an", "-l"], limit: 4)) } }
    }
    /// Columns: address, hardware, when the word sent to it goes stale, when the one heard from it does, card, references, tries.
    static func answers(_ router: String, in table: String) -> Bool? {
        for line in table.split(separator: "\n") {
            let w = line.split(whereSeparator: \.isWhitespace)
            guard w.count >= 5, w[0] == router else { continue }
            if w[1] == "(incomplete)" { return false }
            if w[3].first?.isNumber == true { return true }
            if w[3] == "expired", w.count > 6, let tries = Int(w[6]), tries > 0 { return false }
            return nil
        }
        return nil
    }

    private static func answers(_ host: String, _ port: NWEndpoint.Port) async -> Bool {
        let line = NWConnection(host: .init(host), port: port, using: .tcp), queue = DispatchQueue(label: "uz.cubeam.outage")
        return await withCheckedContinuation { c in
            nonisolated(unsafe) var isDone = false
            @Sendable func end(_ ok: Bool) {
                guard !isDone else { return }
                isDone = true
                line.stateUpdateHandler = nil
                line.cancel()
                c.resume(returning: ok)
            }
            line.stateUpdateHandler = { s in
                switch s {
                case .ready: end(true)
                case .failed, .cancelled: end(false)
                default: break
                }
            }
            line.start(queue: queue)
            queue.asyncAfter(deadline: .now() + 3) { end(false) }
        }
    }
}
