#if DEBUG
import Foundation

extension NetworkBook {
    /// A year and a quarter that never was, for pictures: the same made-up networks, days and amounts as in the drawing of the panel.
    public static func madeUp(names: (home: String, work: String, cafe: String), now: Date = .now) -> NetworkBook {
        func rnd(_ n: Double) -> Double { let x = sin(n * 127.1 + 11.7) * 43758.5453; return x - x.rounded(.down) }
        var b = NetworkBook()
        let kinds: [(marks: NetworkMarks, name: String?, gb: Double, hours: Double)] = [
            (NetworkMarks(router: "a", profile: "1"), names.home, 52.3, 214), (NetworkMarks(router: "b", profile: "2"), names.work, 18.9, 96), (NetworkMarks(router: "c", profile: "3"), names.cafe, 3.1, 7),
            (NetworkMarks(router: "d", serial: "1", device: "iPhone 17 Pro", isApple: true), nil, 7.4, 11), (NetworkMarks(router: "e", serial: "2", device: "iPhone SE", isApple: true), nil, 2.2, 3),
            (NetworkMarks(isCable: true, router: "f"), nil, 2.5, 4)]
        let ids = kinds.map { b.join($0.marks) }
        for (i, k) in kinds.enumerated() { if let n = k.name { b.rename(ids[i], to: n) } }
        let calendar = Calendar.current, c = calendar.dateComponents([.year, .month, .day], from: now), last = c.year! * 12 + c.month! - 1, first = last - 15, today = c.day!
        for key in first...last {
            let start = calendar.date(from: DateComponents(year: key / 12, month: key % 12 + 1, day: 1))!, length = calendar.range(of: .day, in: .month, for: start)!.count
            let lead = (calendar.component(.weekday, from: start) + 5) % 7, from = key == first ? 14 : 1, to = key == last ? today : length
            let part = key == last ? 1 : key == first ? 0.5 : 0.62 + 0.6 * rnd(Double(key) * 7)
            let fixed: [Int: (Double, Double)] = key == last ? [0: (4.22, 500), 3: (2.59, 110), 5: (0.61, 35)] : [:]
            for (k, kind) in kinds.enumerated() {
                let w = (1...length).map { d -> Double in
                    let rests = (lead + d - 1) % 7 > 4, x = rnd(Double(d) * 3 + Double(k) * 41 + Double(key) * 7)
                    if d < from || d > to || (key == last && d == today) { return 0 }
                    return [rests ? 1.2 + x * 1.6 : 0.5 + x * 0.9, rests ? 0 : 0.6 + x * 0.6, x > 0.82 ? x : 0, x > 0.55 ? x * x : 0, x > 0.86 ? x : 0, x > 0.8 ? x : 0][k]
                }
                let sum = w.reduce(0, +), busy = Double(w.filter { $0 > 0 }.count)
                guard sum > 0 else { continue }
                let all = (kind.gb * part * 10).rounded() / 10, minutes = max(1, (kind.hours * part).rounded()) * 60, n = fixed[k] ?? (0, 0)
                var days = w.map { ($0 / sum * (all - n.0) * 100).rounded() / 100 }, spent = w.map { $0 > 0 ? (($0 / sum + 1 / busy) / 2 * (minutes - n.1)).rounded() : 0 }
                if key == last { days[today - 1] = n.0; spent[today - 1] = n.1 }
                let top = w.firstIndex(of: w.max()!)!
                days[top] += all - days.reduce(0, +)
                for d in 1...length where days[d - 1] > 0 {
                    b.add(Use(down: Int64(days[d - 1] * 0.94e9), up: Int64(days[d - 1] * 0.06e9), seconds: spent[d - 1] * 60), to: ids[k], on: DiskHistory.day(start) + d - 1)
                }
            }
        }
        b.stay = Stay(trace: ids[0], began: now.addingTimeInterval(-15_600))
        b.isOn = true
        func user(_ name: String, _ bundle: String, _ tool: String? = nil) -> User { User(name: name, bundle: bundle, tool: tool) }
        b.add([(user("Telegram", "/Applications/Telegram.app"), 1_400_000_000), (user("Safari", "/Applications/Safari.app"), 1_000_000_000), (user("claude", "", "claude"), 440_000_000)], on: DiskHistory.day(now))
        b.stay?.use = Use(down: 2_960_000_000, up: 180_000_000, seconds: 15_600)
        return b
    }
}
#endif
