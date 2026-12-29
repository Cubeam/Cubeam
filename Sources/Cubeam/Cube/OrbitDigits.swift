import CoreGraphics
import Metal

/// The numbers in the lids of the disk map: lines of one width, as the light in a seam is one, drawn by ourselves. Each has a page that holds how far every point
/// is from the edge of the line, so it stays sharp however large the cube is.
@MainActor final class OrbitDigits {
    /// Where a number is written, and how large its letters are there in parts of the page.
    struct Page { let at: Int, em: Float }

    let texture: MTLTexture
    private let device: MTLDevice, queue: MTLCommandQueue
    private var book: [String: (page: Page, used: Int)] = [:], clock = 0, isFresh = false, asked: Set<String> = []
    /// A number that was missing in the last picture is there.
    var isReady: (() -> Void)?
    nonisolated private static let side = 384
    private static let pages = 28

    init?(_ kit: CubeKit) {
        let d = MTLTextureDescriptor()
        d.textureType = .type2DArray
        d.pixelFormat = .r16Float
        (d.width, d.height, d.arrayLength, d.mipmapLevelCount) = (Self.side, Self.side, Self.pages, 6)
        d.usage = .shaderRead
        guard let t = kit.device.makeTexture(descriptor: d) else { return nil }
        (texture, device, queue) = (t, kit.device, kit.queue)
    }

    /// `now`: the picture waits for it. Otherwise nil until it is worked out elsewhere: ten new ones in one picture would be seen as a halt.
    func page(_ text: String, now: Bool) -> Page? {
        clock += 1
        if let had = book[text] {
            book[text]?.used = clock
            return had.page
        }
        if now { return write(text, Self.field(text), Self.em(text)) }
        prepare([text])
        return nil
    }
    /// What will soon be asked for.
    func prepare(_ all: [String]) {
        for text in all where !text.isEmpty && book[text] == nil && !asked.contains(text) {
            asked.insert(text)
            Task {
                let made = await Task.detached(priority: .userInitiated) { (field: OrbitDigits.field(text), em: OrbitDigits.em(text)) }.value
                asked.remove(text)
                if book[text] == nil { _ = write(text, made.field, made.em) }
                isReady?()
            }
        }
    }
    /// The one that was not asked for the longest gives its page to a new one.
    private func write(_ text: String, _ field: [Float16], _ em: Float) -> Page {
        var at = book.count
        if at >= Self.pages, let old = book.min(by: { $0.value.used < $1.value.used }) {
            book[old.key] = nil
            at = old.value.page.at
        }
        field.withUnsafeBytes { texture.replace(region: MTLRegionMake2D(0, 0, Self.side, Self.side), mipmapLevel: 0, slice: at, withBytes: $0.baseAddress!, bytesPerRow: Self.side * 2, bytesPerImage: Self.side * Self.side * 2) }
        isFresh = true
        let page = Page(at: at, em: em)
        book[text] = (page, clock)
        return page
    }
    /// Before a picture with new pages is drawn.
    func finish(_ b: MTLCommandBuffer) {
        guard isFresh, let e = b.makeBlitCommandEncoder() else { return }
        e.generateMipmaps(for: texture)
        e.endEncoding()
        isFresh = false
    }

    /// Whether the number can be read on the lid of a cube with an edge of so many points.
    nonisolated static func fits(_ text: String, edge: Double) -> Bool { size(text, edge: edge) >= 12.5 }
    /// How large the letters are on the screen. The lid is flat only inside its round edge, and an even margin stays free.
    nonisolated static func size(_ text: String, edge: Double) -> Double {
        let e = edge / 83, flat = (1 - 1.12 * Double(OrbitCube.round(Float(e))) * 2 / e) * 0.82
        return 0.5 * edge * 2.0.squareRoot() * flat / reach(text)
    }

    // MARK: The lines

    /// Half the page is a little more than the lid.
    nonisolated private static let fill = 0.47
    nonisolated private static func em(_ text: String) -> Float { Float(fill / reach(text)) }
    /// How high a digit is and half the width of its line, in parts of the size of the letters; the unit beside a number is smaller.
    nonisolated private static let high = 0.727, stroke = 0.054, unit = 0.62
    /// Each is 100 high and so wide. Only straight lines and curves, with all points told from the corner.
    nonisolated private static let lines: [Character: (wide: Double, line: String)] = [
        "0": (60, "M30 0C50 0 60 18 60 50S50 100 30 100 0 82 0 50 10 0 30 0Z"), "1": (27, "M0 22L27 0V100"), "2": (58, "M2 28C2 11 13 0 29 0S56 11 56 27C56 41 47 51 36 63L0 100H58"),
        "3": (58, "M3 23C6 9 15 0 29 0 44 0 55 10 55 24S45 47 30 47H24M30 47C47 47 58 57 58 73S46 100 29 100C14 100 3 91 0 76"), "4": (64, "M46 100V0L0 71H64"), "5": (58, "M53 0H11L6 48C12 41 20 37 30 37 47 37 58 50 58 68S46 100 28 100C14 100 4 92 0 78"),
        "6": (60, "M54 15C50 5 42 0 32 0 12 0 0 20 0 55 0 84 12 100 30 100 47 100 60 87 60 68S47 37 31 37C15 37 2 48 0 64"), "7": (56, "M0 0H56L18 100"), "8": (60, "M55 24C55 38 44 48 30 48S5 38 5 24 16 0 30 0 55 10 55 24ZM60 74C60 90 47 100 30 100S0 90 0 74 13 48 30 48 60 58 60 74Z"),
        "9": (60, "M6 85C10 95 18 100 28 100 48 100 60 80 60 45 60 16 48 0 30 0 13 0 0 13 0 32S13 63 29 63C45 63 58 52 60 36"), ",": (8, "M7 95L1 114"), ".": (4, "M2 100L2 100.1"), "<": (50, "M50 16L0 52 50 88"),
        "G": (66, "M62 24C57 9 47 0 34 0 13 0 0 19 0 50S13 100 34 100C53 100 65 87 65 64V55H38"), "B": (60, "M33 48H0M0 0V100H33C50 100 60 90 60 74S50 48 33 48C46 48 55 39 55 24S46 0 33 0Z"), "M": (76, "M0 100V0L38 64 76 0V100"), "K": (58, "M0 0V100M56 0L2 58M22 38L58 100"), "T": (60, "M0 0H60M30 0V100"),
        "Г": (50, "M50 0H0V100"), "Б": (58, "M52 0H0V100H31C48 100 58 89 58 71S48 43 31 43H0"), "М": (76, "M0 100V0L38 64 76 0V100"), "К": (58, "M0 0V100M56 0L2 58M22 38L58 100"), "Т": (60, "M0 0H60M30 0V100"),
    ]

    /// The glyphs of a number side by side: which line, how far to the right it begins, and how large it is. Its foot is at nothing.
    nonisolated private static func row(_ text: String) -> [(line: CGPath, x: Double, size: Double)] {
        var x = 0.0, all: [(CGPath, Double, Double)] = []
        for (n, word) in text.split(whereSeparator: \.isWhitespace).enumerated() {
            if n > 0 { x += 0.16 }
            let size = (n > 0 ? unit : 1) * high / 100
            for c in word {
                let g = lines[c] ?? lines["0"]!
                all.append((path(g.line), x, size))
                x += (g.wide + 31) * size
            }
        }
        return all
    }
    /// Everything that is drawn of a number, with its lines as wide as they are. The size of its letters is 1.
    nonisolated private static func outline(_ text: String) -> CGPath {
        let all = CGMutablePath()
        for g in row(text) {
            let isSmall = g.size < high / 100, to = CGAffineTransform(translationX: g.x, y: -100 * g.size).scaledBy(x: g.size, y: g.size)
            all.addPath(g.line.copy(strokingWithWidth: stroke * 2 / high * 100 * (isSmall ? 1.18 : 1), lineCap: .round, lineJoin: .round, miterLimit: 1), transform: to)
        }
        return all
    }
    /// A lid is seen as a rhomb. Half of the smallest that holds the number; one with a single digit is not written larger than one with two.
    nonisolated private static func reach(_ text: String) -> Double {
        func half(_ t: String) -> Double { let b = outline(t).boundingBoxOfPath; return max(b.width, b.height) / 2.0.squareRoot() }
        return max(half(text), half("00"))
    }

    /// Only `M L H V C S Z` with points from the corner.
    nonisolated private static func path(_ line: String) -> CGPath {
        let p = CGMutablePath()
        var verb: Character = "M", numbers: [Double] = [], word = "", at = CGPoint.zero, handle = CGPoint.zero
        func need() -> Int { switch verb { case "H", "V": 1; case "C": 6; case "S": 4; default: 2 } }
        func take() {
            if let n = Double(word) { numbers.append(n) }
            word = ""
            guard numbers.count == need() else { return }
            func point(_ i: Int) -> CGPoint { CGPoint(x: numbers[i], y: numbers[i + 1]) }
            switch verb {
            case "M": at = point(0); p.move(to: at); verb = "L"
            case "H": at.x = numbers[0]; p.addLine(to: at)
            case "V": at.y = numbers[0]; p.addLine(to: at)
            case "C": p.addCurve(to: point(4), control1: point(0), control2: point(2)); (handle, at) = (point(2), point(4))
            case "S": p.addCurve(to: point(2), control1: CGPoint(x: 2 * at.x - handle.x, y: 2 * at.y - handle.y), control2: point(0)); (handle, at) = (point(0), point(2))
            default: at = point(0); p.addLine(to: at)
            }
            numbers = []
        }
        for c in line {
            if c.isLetter {
                take()
                if c == "Z" { p.closeSubpath() } else { verb = c }
            } else if c == " " { take() } else { word.append(c) }
        }
        take()
        return p
    }

    // MARK: How far it is to the edge

    /// The number lies in the lid from corner to corner. For every point how far it is from the edge of the line, in parts of the page, positive inside.
    nonisolated private static func field(_ text: String) -> [Float16] {
        let n = side
        var bytes = [UInt8](repeating: 0, count: n * n), out = [Float16](repeating: -0.2, count: n * n)
        let shape = outline(text), box = shape.boundingBoxOfPath, scale = Double(n) * fill / reach(text)
        bytes.withUnsafeMutableBytes { p in
            guard let c = CGContext(data: p.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            c.translateBy(x: Double(n) / 2, y: Double(n) / 2)
            c.scaleBy(x: scale, y: -scale)
            c.rotate(by: -.pi / 4)
            c.translateBy(x: -box.midX, y: -box.midY)
            c.setFillColor(gray: 1, alpha: 1)
            // One after another: where two lines cross, both count.
            c.addPath(shape)
            c.fillPath(using: .winding)
        }
        // Only where the number stands and a little around it: more than half of the page is empty.
        var x0 = n, x1 = -1, y0 = n, y1 = -1
        for y in 0..<n { for x in 0..<n where bytes[y * n + x] > 0 { (x0, x1, y0, y1) = (min(x0, x), max(x1, x), min(y0, y), max(y1, y)) } }
        guard x1 >= x0 else { return out }
        let pad = n * 6 / 100
        (x0, y0, x1, y1) = (max(0, x0 - pad), max(0, y0 - pad), min(n - 1, x1 + pad), min(n - 1, y1 + pad))
        let w = x1 - x0 + 1, h = y1 - y0 + 1, far: Float = 1e10
        var outer = [Float](repeating: 0, count: w * h), inner = outer
        for y in 0..<h { for x in 0..<w {
            // A point that is half covered tells where in it the edge runs.
            let a = Float(bytes[(y + y0) * n + x + x0]) / 255, p = y * w + x, o = max(0, 0.5 - a), i = max(0, a - 0.5)
            outer[p] = a >= 1 ? 0 : a <= 0 ? far : o * o
            inner[p] = a >= 1 ? far : a <= 0 ? 0 : i * i
        } }
        spread(&outer, w, h)
        spread(&inner, w, h)
        for y in 0..<h { for x in 0..<w { let p = y * w + x; out[(y + y0) * n + x + x0] = Float16(max(-0.2, (inner[p].squareRoot() - outer[p].squareRoot()) / Float(n))) } }
        return out
    }
    /// The square of the way to the nearest point, first down and then across (Felzenszwalb and Huttenlocher).
    nonisolated private static func spread(_ g: inout [Float], _ w: Int, _ h: Int) {
        let long = max(w, h), far: Float = 1e10
        var f = [Float](repeating: 0, count: long), z = [Float](repeating: 0, count: long + 1), at = [Int](repeating: 0, count: long)
        g.withUnsafeMutableBufferPointer { g in
            func line(_ from: Int, _ step: Int, _ m: Int) {
                var any = false
                for q in 0..<m { f[q] = g[from + q * step]; if f[q] < far { any = true } }
                guard any else { return }
                var k = 0
                (at[0], z[0], z[1]) = (0, -far, far)
                for q in 1..<max(1, m) {
                    func meets(_ r: Int) -> Float { (f[q] - f[r] + Float(q * q - r * r)) / Float(2 * (q - r)) }
                    // Nothing lies before the first one.
                    while k > 0, meets(at[k]) <= z[k] { k -= 1 }
                    let s = meets(at[k])
                    k += 1
                    (at[k], z[k], z[k + 1]) = (q, s, far)
                }
                k = 0
                for q in 0..<m {
                    while z[k + 1] < Float(q) { k += 1 }
                    let r = at[k]
                    g[from + q * step] = f[r] + Float((q - r) * (q - r))
                }
            }
            for x in 0..<w { line(x, w, h) }
            for y in 0..<h { line(y * w, 1, w) }
        }
    }
}
