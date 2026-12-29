import Darwin
import Foundation
import IOKit
import Network
import Synchronization
import SystemConfiguration

/// Which networks this Mac is joined to just now. macOS says when something changes, so in between nothing is asked.
/// It needs no permission: the name of a Wi-Fi and the place of the Mac are never asked for.
final class NetworkWatch: @unchecked Sendable {
    private let queue = DispatchQueue(label: "uz.cubeam.networks", qos: .utility)
    private let found = Mutex<[NetworkLink]>([])
    private let paths = [NWPathMonitor(requiredInterfaceType: .wifi), NWPathMonitor(requiredInterfaceType: .wiredEthernet)]
    // Below is touched on the queue only.
    private var store: SCDynamicStore?
    private var metered: [Int: String] = [:]
    private final class Weak { weak var watch: NetworkWatch? }

    /// The way out comes first.
    var links: [NetworkLink] { found.withLock { $0 } }

    private static let keys = ["State:/Network/Global/IPv4", "State:/Network/Global/IPv6", "Setup:/Network/Global/IPv4"]
    private static let patterns = ["State:/Network/Service/[^/]+/IPv4", "State:/Network/Service/[^/]+/IPv6", "State:/Network/Interface/[^/]+/AirPort"]

    init() {
        let me = Weak()
        var context = SCDynamicStoreContext(version: 0, info: Unmanaged.passUnretained(me).toOpaque(),
                                            retain: { UnsafeRawPointer(Unmanaged<Weak>.fromOpaque($0).retain().toOpaque()) },
                                            release: { Unmanaged<Weak>.fromOpaque($0).release() }, copyDescription: nil)
        store = SCDynamicStoreCreate(nil, "Cubeam" as CFString, { _, _, me in
            if let me { Unmanaged<Weak>.fromOpaque(me).takeUnretainedValue().watch?.read() }
        }, &context)
        me.watch = self
        if let store {
            SCDynamicStoreSetNotificationKeys(store, Self.keys as CFArray, Self.patterns as CFArray)
            SCDynamicStoreSetDispatchQueue(store, queue)
        }
        for (i, path) in paths.enumerated() {
            path.pathUpdateHandler = { [weak self] p in
                guard let self else { return }
                metered[i] = p.status == .satisfied && p.isExpensive ? p.availableInterfaces.first?.name : nil
                read()
            }
            path.start(queue: queue)
        }
        queue.async { [weak self] in self?.read() }
    }
    deinit {
        if let store { SCDynamicStoreSetDispatchQueue(store, nil) }
        paths.forEach { $0.cancel() }
    }

    private func read() {
        guard let store, let all = SCDynamicStoreCopyMultiple(store, Self.keys as CFArray, Self.patterns as CFArray) as? [String: [String: Any]] else { return }
        let metered = Set(metered.values)
        let links = Self.ways(all, real: NetworkMeter.links()).compactMap { way -> NetworkLink? in
            let card = if_nametoindex(way.card)
            return card > 0 ? NetworkLink(card: card, marks: way.marks(plug: Plug(way.card)), isMetered: metered.contains(way.card)) : nil
        }
        found.withLock { $0 = links }
    }

    /// A card with a router behind it, as macOS describes it.
    struct Way: Equatable {
        var card: String
        /// The router's address in the network and on the hardware.
        var router: String, hardware: String?
        /// nil for a cable.
        var profile: String?, isCable = true

        func marks(plug: Plug?) -> NetworkMarks {
            // An iPhone gives itself this address in the network it makes, always.
            let isApple = plug?.isApple == true || router == "172.20.10.1"
            return NetworkMarks(isCable: isCable, router: hardware, profile: profile, serial: plug?.serial, device: plug?.name, isApple: isApple)
        }
    }

    /// `real`: cards that exist. A tunnel is not a network of its own, what goes through it goes out by one of these.
    static func ways(_ all: [String: [String: Any]], real: Set<String>) -> [Way] {
        func global(_ kind: String) -> [String: Any] { all["State:/Network/Global/\(kind)"] ?? [:] }
        let order = all["Setup:/Network/Global/IPv4"]?["ServiceOrder"] as? [String] ?? []
        var out: [String: (way: Way, place: Int)] = [:]
        for kind in ["IPv4", "IPv6"] {
            for (key, d) in all where key.hasPrefix("State:/Network/Service/") && key.hasSuffix("/\(kind)") {
                guard let card = d["InterfaceName"] as? String, real.contains(card), let router = d["Router"] as? String, !router.isEmpty else { continue }
                let service = key.split(separator: "/").dropLast().last.map(String.init) ?? ""
                let hardware = (d["ARPResolvedHardwareAddress"] as? String ?? Self.hardware(in: d["NetworkSignature"] as? String)).flatMap { Self.isShared($0) ? nil : $0.lowercased() }
                if let old = out[card] {
                    // An iPhone may give no address of the old kind at all. Then the new kind knows its hardware.
                    if old.way.hardware == nil { out[card]?.way.hardware = hardware }
                    continue
                }
                let air = all["State:/Network/Interface/\(card)/AirPort"]
                let profile = (air?["ProfileID"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                out[card] = (Way(card: card, router: router, hardware: hardware, profile: profile, isCable: air == nil), order.firstIndex(of: service) ?? order.count)
            }
        }
        let main = ["IPv4", "IPv6"].lazy.compactMap { global($0)["PrimaryInterface"] as? String }.first { out[$0] != nil }
        return out.values.sorted { ($0.way.card == main ? -1 : $0.place, $0.way.card) < ($1.way.card == main ? -1 : $1.place, $1.way.card) }.map(\.way)
    }

    /// "IPv6.Prefix=…;IPv6.RouterHardwareAddress=48:55:…"
    private static func hardware(in signature: String?) -> String? {
        signature?.split(separator: ";").first { $0.contains("RouterHardwareAddress=") }.flatMap { $0.split(separator: "=").last }.map(String.init)
    }
    /// Big offices put several routers behind one address, and that address is the same in every such office.
    private static func isShared(_ hardware: String) -> Bool {
        let h = hardware.lowercased()
        return ["00:00:5e:00:0", "0:0:5e:0:", "00:00:0c:07:ac", "0:0:c:7:ac", "00:00:0c:9f:f", "0:0:c:9f:f"].contains { h.hasPrefix($0) } || h.allSatisfy { $0 == "0" || $0 == ":" }
    }

    /// What is on the other end of a USB cable.
    struct Plug: Equatable {
        var name: String?, serial: String?, isApple = false
        init(name: String?, serial: String?, maker: Int?) {
            self.name = name; self.serial = serial
            isApple = maker == 0x05ac && (name?.hasPrefix("iPhone") == true || name?.hasPrefix("iPad") == true)
        }
        init?(_ card: String) {
            let s = IOServiceGetMatchingService(kIOMainPortDefault, IOBSDNameMatching(kIOMainPortDefault, 0, card))
            guard s != 0 else { return nil }
            defer { IOObjectRelease(s) }
            func find<T>(_ keys: String...) -> T? {
                keys.lazy.compactMap { IORegistryEntrySearchCFProperty(s, kIOServicePlane, $0 as CFString, nil, IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)) as? T }.first
            }
            guard let name: String = find("USB Product Name", "kUSBProductString") else { return nil }
            self.init(name: name, serial: find("USB Serial Number", "kUSBSerialNumberString"), maker: find("idVendor"))
        }
    }
}
