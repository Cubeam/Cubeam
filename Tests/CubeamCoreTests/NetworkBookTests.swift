import Foundation
import Testing
@testable import CubeamCore

@Suite struct NetworkBookTests {
    /// A made-up Mac: a second passes, bytes go by, networks come and go.
    private struct Mac {
        var tally = NetworkTally(), now = 1000.0, awake = 1000.0, date = Date(timeIntervalSince1970: 1_798_000_000)
        var counts: [UInt32: NetworkTally.Count] = [:]
        var day: Int { DiskHistory.day(date) }
        var today: ClosedRange<Int> { day...day }
        init() { tally.wakeUp(boot: "a", awake: awake) }

        /// `down` bytes a second on every card that is joined to something.
        mutating func pass(_ seconds: Int, on links: [NetworkLink], down: UInt64 = 0, step: Double = 1) {
            for _ in 0..<seconds {
                now += step; awake += step; date += step
                for l in links { counts[l.card, default: .init(down: 9_000_000, up: 5_000)].down += down }
                tally.note(counts, links, now: now, awake: awake, at: date)
            }
        }
        mutating func sleep(_ seconds: Double) { now += seconds; date += seconds }
        func use(_ i: Int) -> NetworkBook.Use { tally.book.use(of: tally.book.networks[i].id, in: 0...100_000) }
    }
    private func wifi(_ profile: String, _ router: String?, card: UInt32 = 4, metered: Bool = false) -> NetworkLink {
        NetworkLink(card: card, marks: .init(isCable: false, router: router, profile: profile), isMetered: metered)
    }
    private func cable(_ router: String?, card: UInt32 = 9) -> NetworkLink { NetworkLink(card: card, marks: .init(isCable: true, router: router)) }
    private func iPhone(_ profile: String, _ router: String) -> NetworkLink { NetworkLink(card: 4, marks: .init(router: router, profile: profile, isApple: true), isMetered: true) }

    @Test func eachNetworkHasItsOwnFigures() {
        var mac = Mac()
        mac.pass(101, on: [wifi("home", "h")], down: 1000)
        mac.pass(3, on: [])
        mac.pass(61, on: [wifi("work", "w")], down: 50)
        let book = mac.tally.book
        #expect(book.networks.map(\.kind) == [.wifi, .wifi])
        // The very first look only says where the counters stand.
        #expect(mac.use(0) == .init(down: 100_000, seconds: 100))
        #expect(mac.use(1).down == 61 * 50 && mac.use(1).seconds == 61)
        #expect(book.now?.network.id == book.networks[1].id && book.now?.use.down == 61 * 50)
        #expect(book.use(in: mac.today).bytes == 100_000 + 61 * 50)
        #expect(book.shares(in: mac.today).map(\.use.down) == [100_000, 3050])
    }

    @Test func theOldRouterBesideTheNewNameIsNotBelieved() {
        var mac = Mac()
        mac.pass(20, on: [wifi("home", "h")], down: 10)
        // For a moment macOS shows the new Wi-Fi with the router of the old one.
        mac.pass(3, on: [wifi("work", "h")], down: 10)
        mac.pass(20, on: [wifi("work", "w")], down: 10)
        #expect(mac.tally.book.networks.count == 2 && mac.tally.book.traces.count == 2)
        #expect(mac.use(0).down == 200 && mac.use(1).down == 220)
    }

    @Test func aNetworkIsKnownByItsRouterOrItsName() {
        var mac = Mac()
        // Two bands of one router, then a second router with the name of the first band.
        mac.pass(10, on: [wifi("home", "h")]); mac.pass(10, on: [wifi("home 5G", "h")]); mac.pass(10, on: [wifi("home", "attic")])
        #expect(mac.tally.book.networks.count == 1 && mac.tally.book.traces.count == 3)
        // The same router over a cable is another way out.
        mac.pass(10, on: [cable("h")])
        #expect(mac.tally.book.networks.map(\.kind) == [.wifi, .cable])
    }

    @Test func phonesAreToldApart() {
        var mac = Mac()
        mac.pass(10, on: [iPhone("Olim", "1")], down: 7); mac.pass(10, on: [iPhone("Ali", "2")], down: 3)
        #expect(mac.tally.book.networks.map(\.kind) == [.iPhone, .iPhone])
        // The cable of the first one: the same router behind it.
        mac.pass(10, on: [NetworkLink(card: 12, marks: .init(isCable: true, router: "1", serial: "s", device: "iPhone", isApple: true))], down: 100)
        #expect(mac.tally.book.networks.count == 2 && mac.tally.book.networks[0].device == "iPhone")
        // Later its address is another one, but the serial number is the same.
        mac.pass(10, on: [NetworkLink(card: 12, marks: .init(isCable: true, router: "7", serial: "s", device: "iPhone", isApple: true))], down: 100)
        #expect(mac.tally.book.networks.count == 2)
    }

    @Test func phonesOfOneNameCountAsOneUntilTheirAddressesProveOtherwise() {
        var mac = Mac()
        let first = iPhone("iPhone", "1"), second = iPhone("iPhone", "2")
        mac.pass(10, on: [first], down: 10); mac.pass(10, on: [second], down: 20)
        #expect(mac.tally.book.networks.count == 1)
        // An address that comes back is not a made-up one, so these were two phones all along.
        mac.pass(10, on: [first], down: 10)
        #expect(mac.tally.book.networks.count == 2 && mac.tally.book.shares(in: mac.today).count == 2)
        // A phone that makes up a new address each time never comes back with an old one.
        var other = Mac()
        for i in 1...6 { other.pass(10, on: [iPhone("iPhone", "\(i)")]); other.pass(2, on: []) }
        #expect(other.tally.book.networks.count == 1)
    }

    @Test func aPhoneThatIsNoIPhoneIsKnownByItsPrice() {
        var mac = Mac()
        // Right after a change macOS may still speak of the network before.
        mac.pass(7, on: [wifi("cafe", "c", metered: true)]); mac.pass(30, on: [wifi("cafe", "c")])
        #expect(mac.tally.book.networks.map(\.kind) == [.wifi])
        mac.pass(20, on: [wifi("Galaxy", "g", metered: true)])
        #expect(mac.tally.book.networks.map(\.kind) == [.wifi, .hotspot])
    }

    @Test func bytesGoByCardAndTimeByTheWayOut() {
        var mac = Mac()
        // The cable is the way out, the Wi-Fi beside it still moves a little.
        mac.pass(51, on: [cable("h"), wifi("home", "h")], down: 10)
        #expect(mac.use(0) == .init(down: 500, seconds: 50) && mac.use(1) == .init(down: 500, seconds: 0))
        #expect(mac.tally.book.now?.network.kind == .cable && mac.tally.book.now?.use.down == 500)
        #expect(mac.tally.book.use(in: mac.today).seconds == 50)
    }

    @Test func sleepAndShortBreaksDoNotEndAStay() throws {
        var mac = Mac()
        mac.pass(31, on: [wifi("home", "h")], down: 10)
        let began = try #require(mac.tally.book.now).began
        mac.sleep(30_000); mac.pass(4, on: []); mac.pass(30, on: [wifi("home", "h")], down: 10)
        #expect(mac.tally.book.now?.began == began && mac.tally.book.now?.use.down == 600)
        // Time asleep is not time on the internet.
        #expect(mac.tally.book.now?.use.seconds == 60)
        mac.pass(700, on: [])
        #expect(mac.tally.book.now == nil)
        mac.pass(10, on: [wifi("home", "h")], down: 1)
        let again = try #require(mac.tally.book.now)
        #expect(again.began > began && again.use.down == 10 && mac.tally.book.networks.count == 1)
        // Somewhere else and back again is a new stay as well.
        mac.pass(10, on: [wifi("work", "w")]); mac.pass(10, on: [wifi("home", "h")], down: 1)
        #expect(try #require(mac.tally.book.now).began > again.began)
    }

    @Test func whatPassedBeforeAnUnknownMomentIsGivenToNobody() {
        var mac = Mac()
        mac.pass(21, on: [wifi("home", "h")], down: 10)
        // The lid was closed at home and opened at work.
        mac.sleep(5000)
        mac.counts[4]!.down += 1_000_000
        mac.pass(10, on: [wifi("work", "w")], down: 10)
        #expect(mac.use(0).down == 200 && mac.use(1).down < 101)
        // Closed and opened in the same place: it all went by there.
        mac.sleep(5000)
        mac.counts[4]!.down += 1_000_000
        mac.pass(1, on: [wifi("work", "w")])
        #expect(mac.use(1).down > 1_000_000)
    }

    @Test func aCardThatWasPulledOutCountsFromNothing() {
        var mac = Mac()
        mac.pass(11, on: [cable("h")], down: 10)
        mac.counts[9] = .init(down: 5, up: 0)
        mac.pass(1, on: [cable("h")])
        #expect(mac.use(0).down == 100)
    }

    @Test func aCounterThatStartsOverLosesNothing() {
        var mac = Mac()
        mac.pass(10, on: [wifi("home", "h")])
        mac.counts[4]!.down = (1 << 32) - 400
        mac.tally = NetworkTally(); mac.tally.wakeUp(boot: "a", awake: mac.awake)
        mac.pass(10, on: [wifi("home", "h")])
        let before = mac.use(0).down
        mac.counts[4]!.down = 600
        mac.pass(1, on: [wifi("home", "h")])
        #expect(mac.use(0).down - before == 1000)
        #expect(NetworkTally.passed(9_000_000, 5) == 0 && NetworkTally.passed(1 << 40, 5) == 0 && NetworkTally.passed(5, 1 << 40) == (1 << 40) - 5)
    }

    @Test func aNetworkWithoutARouterAddressIsTakenAsItIs() {
        var mac = Mac()
        mac.pass(20, on: [cable(nil)], down: 10)
        #expect(mac.tally.book.networks.isEmpty)
        mac.pass(20, on: [cable(nil)], down: 10)
        #expect(mac.tally.book.networks.map(\.kind) == [.cable] && mac.use(0).down == 390)
    }

    @Test func daysMonthsAndYears() {
        var mac = Mac()
        mac.pass(11, on: [wifi("home", "h")], down: 100)
        let first = mac.day
        mac.sleep(3 * 86_400); mac.pass(10, on: [wifi("home", "h")], down: 1)
        let book = mac.tally.book, all = book.daily(in: 0...100_000)
        #expect(all.map(\.day) == [first, first + 3] && all.map(\.use.down) == [1000, 10] && book.began == first)
        #expect(book.use(in: first + 1...first + 2) == .init())
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tashkent")!
        let date = calendar.date(from: DateComponents(year: 2028, month: 2, day: 29, hour: 23))!
        #expect(NetworkBook.days(of: .day, around: date, calendar).count == 1 && NetworkBook.days(of: .month, around: date, calendar).count == 29 && NetworkBook.days(of: .year, around: date, calendar).count == 366)
        #expect(NetworkBook.days(of: .month, around: date, calendar).contains(DiskHistory.day(date, calendar)))
    }

    @Test func aNameStaysWithTheNetwork() {
        var mac = Mac()
        mac.pass(10, on: [wifi("home", "h")])
        let id = mac.tally.book.networks[0].id
        mac.tally.book.rename(id, to: " Uy ")
        mac.pass(10, on: [wifi("home 5G", "h")])
        #expect(mac.tally.book.networks.map(\.name) == ["Uy"] && mac.tally.book.now?.network.name == "Uy")
        mac.tally.book.rename(id, to: "")
        #expect(mac.tally.book.networks.map(\.name) == [nil])
    }

    // MARK: On the disk

    private func scratch() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appending(path: "networks-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u.appending(path: "networks")
    }

    @Test func goesOnWhereTheLastOneStopped() throws {
        let file = try scratch()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        var mac = Mac()
        mac.pass(21, on: [wifi("home", "h")], down: 10)
        let began = mac.tally.book.now?.began
        try NetworkKeeper.save(mac.tally, file)
        // An update: nobody counted for twenty seconds, but the card did.
        var next = try #require(NetworkKeeper.load(file))
        next.wakeUp(boot: "a", awake: mac.awake + 20)
        mac.tally = next
        mac.counts[4]!.down += 5000
        mac.pass(1, on: [wifi("home", "h")], step: 20)
        #expect(mac.use(0) == .init(down: 5200, seconds: 40) && mac.tally.book.now?.began == began)
        // Hours later, or after the Mac was started again, it is not known what happened meanwhile.
        for (boot, later) in [("a", 5000.0), ("b", 20.0)] {
            var m = mac
            m.tally.wakeUp(boot: boot, awake: m.awake + later)
            m.counts[4]!.down += 7_000_000
            m.pass(1, on: [wifi("home", "h")], step: later)
            m.pass(10, on: [wifi("home", "h")], down: 1)
            #expect(m.use(0).down == 5210 && m.tally.book.now?.use.down == 10)
        }
    }

    @Test func neverThrowsAwayWhatItCannotRead() throws {
        let file = try scratch(), folder = file.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(NetworkKeeper.load(file) != nil)
        try Data("not a book".utf8).write(to: file)
        #expect(NetworkKeeper.read(file).networks.isEmpty && FileManager.default.fileExists(atPath: file.path))
        #expect(NetworkKeeper.load(file)?.book.networks.isEmpty == true)
        let left = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        #expect(left.count == 1)
        #expect(try Data(contentsOf: #require(left.first)) == Data("not a book".utf8))
    }

    @Test func keepsNoAddressAsItIs() throws {
        let marks = NetworkMarks(router: "48:55:aa:bb:cc:dd", profile: "374f", serial: "00008130", device: "iPhone"), sealed = marks.sealed(with: "x")
        #expect(sealed == marks.sealed(with: "x") && sealed != marks.sealed(with: "y") && sealed.device == "iPhone")
        #expect(Set([sealed.router, sealed.profile, sealed.serial]).isDisjoint(with: [marks.router, marks.profile, marks.serial]))
        #expect(NetworkMarks(isCable: true).sealed(with: "x") == NetworkMarks(isCable: true))
    }

    /// Ten years of three networks a day.
    @Test func staysSmall() throws {
        let file = try scratch()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        var t = NetworkTally()
        let ids = (0..<30).map { t.book.join(.init(router: "r\($0)", profile: "p\($0)")) }
        for day in 0..<3650 { for k in 0..<3 { t.book.add(.init(down: Int64(day * 7_919_317 % 9_000_000_011), up: Int64(day * 104_729 % 900_000_001), seconds: Double(day * 31 % 28_000)), to: ids[(day + k * 7) % 30], on: 20_000 + day) } }
        let from = ContinuousClock.now
        try NetworkKeeper.save(t, file)
        let took = ContinuousClock.now - from, size = try #require(try file.resourceValues(forKeys: [.fileSizeKey]).fileSize)
        #expect(size < 600_000 && took < .seconds(2))
        #expect(NetworkKeeper.load(file)?.book == t.book)
        let rights = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
        #expect(rights == 0o600)
    }

    // MARK: What macOS says

    private let service = "State:/Network/Service/"
    @Test func findsTheWaysOut() {
        let all: [String: [String: Any]] = [
            "State:/Network/Global/IPv4": ["PrimaryInterface": "utun4"], "Setup:/Network/Global/IPv4": ["ServiceOrder": ["B", "A"]],
            service + "A/IPv4": ["InterfaceName": "en0", "Router": "192.168.1.1", "ARPResolvedHardwareAddress": "48:55:AA:00:00:01"],
            service + "A/IPv6": ["InterfaceName": "en0", "Router": "fe80::1", "NetworkSignature": "IPv6.Prefix=2a05::/64;IPv6.RouterHardwareAddress=48:55:aa:00:00:02"],
            service + "B/IPv4": ["InterfaceName": "en4", "Router": "10.0.0.1", "ARPResolvedHardwareAddress": "00:00:5e:00:01:07"],
            service + "V/IPv4": ["InterfaceName": "utun4", "Router": "10.8.0.1"],
            // Two Macs on one cable: no router, no internet.
            service + "T/IPv4": ["InterfaceName": "bridge0", "Addresses": ["169.254.1.2"]],
            "State:/Network/Interface/en0/AirPort": ["ProfileID": "374f", "SSID_STR": ""],
        ]
        let ways = NetworkWatch.ways(all, real: ["en0", "en4", "bridge0"])
        // Behind a tunnel the order the person has set decides. The address many offices share is no mark.
        #expect(ways == [.init(card: "en4", router: "10.0.0.1", hardware: nil), .init(card: "en0", router: "192.168.1.1", hardware: "48:55:aa:00:00:01", profile: "374f", isCable: false)])
        var direct = all
        direct["State:/Network/Global/IPv4"] = ["PrimaryInterface": "en0"]
        #expect(NetworkWatch.ways(direct, real: ["en0", "en4"]).map(\.card) == ["en0", "en4"])
    }

    @Test func knowsAnIPhone() {
        // Over the air, by the address every iPhone gives itself.
        #expect(NetworkWatch.Way(card: "en0", router: "172.20.10.1", hardware: "aa", profile: "p", isCable: false).marks(plug: nil).isApple)
        // On the cable, by its maker and name; no router of the old kind.
        let all: [String: [String: Any]] = [
            "State:/Network/Global/IPv6": ["PrimaryInterface": "en8"],
            service + "P/IPv4": ["InterfaceName": "en8", "Router": "192.0.0.1"],
            service + "P/IPv6": ["InterfaceName": "en8", "Router": "fe80::2", "NetworkSignature": "IPv6.Prefix=2a02::/64;IPv6.RouterHardwareAddress=ee:55:aa:00:00:64"],
        ]
        let marks = NetworkWatch.ways(all, real: ["en8"]).map { $0.marks(plug: .init(name: "iPhone", serial: "s", maker: 0x05ac)) }
        #expect(marks == [.init(isCable: true, router: "ee:55:aa:00:00:64", serial: "s", device: "iPhone", isApple: true)])
        #expect(!NetworkWatch.Way(card: "en4", router: "192.168.1.1", hardware: "b").marks(plug: .init(name: "AX88179A", serial: "1", maker: 2965)).isApple)
    }

    // MARK: This very Mac

    @Test func countsByItself() async throws {
        let file = try scratch()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let keeper = NetworkKeeper(file), second = NetworkKeeper(file)
        let from = Clock.awake
        for _ in 0..<3 {
            let counts = NetworkMeter.counts(of: keeper.cards)
            keeper.note(counts, now: Clock.now, awake: Clock.awake)
            second.note(counts, now: Clock.now, awake: Clock.awake)
            try await Task.sleep(for: .milliseconds(300))
        }
        #expect(Clock.awake > from)
        keeper.saveNow(); second.saveNow()
        // Only one of them writes.
        #expect(FileManager.default.fileExists(atPath: file.path) && second.book.networks.isEmpty)
    }
}
