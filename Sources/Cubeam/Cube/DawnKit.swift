import AppKit
import CubeamCore
import CoreText
import Metal
import QuartzCore
import simd

/// What it takes to draw `CubeDawn`: made when it is needed and thrown away after it.
final class DawnKit: @unchecked Sendable {
    /// The same layout as `Letter` in `CubeShader`.
    struct Letter { var at = SIMD4<Float>(), ink = SIMD4<Float>(), more = SIMD4<Float>() }
    /// Words of one card: what somebody does and the name, or the last words alone.
    private struct Words { let role: Row?, name: Row }
    private struct Row { let middles: [Double?], width: Double, glyphs: [Int], size: Double, spread: Double }

    let sky, ray, fineRay, air, gleam, page, last, letter, tile: MTLRenderPipelineState
    let glyphs: MTLTexture
    /// How many people there are.
    let count: Int
    private let said: [String], words: [Words]
    static let format = MTLPixelFormat.rgba16Float

    /// Takes a moment, so not on the main thread.
    init?(_ kit: CubeKit, _ people: People, _ language: Language) {
        func pipe(_ vertex: String, _ fragment: String, _ formats: [MTLPixelFormat], over: Bool = false, into: Int = 0) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = kit.library.makeFunction(name: vertex)
            d.fragmentFunction = kit.library.makeFunction(name: fragment)
            for (i, format) in formats.enumerated() {
                guard let c = d.colorAttachments[i] else { continue }
                c.pixelFormat = format
                c.writeMask = i == into ? .all : []
                guard over, i == into else { continue }
                c.isBlendingEnabled = true
                (c.sourceRGBBlendFactor, c.sourceAlphaBlendFactor) = (.one, .one)
                (c.destinationRGBBlendFactor, c.destinationAlphaBlendFactor) = (.oneMinusSourceAlpha, .oneMinusSourceAlpha)
            }
            return try kit.device.makeRenderPipelineState(descriptor: d)
        }
        let both = [CubeKit.screen, Self.format]
        do {
            sky = try pipe("pageVertex", "skyFragment", [.r8Unorm])
            ray = try pipe("pageVertex", "rayFragment", [.rg16Float])
            fineRay = try pipe("pageVertex", "fineRayFragment", [.rg16Float])
            air = try pipe("pageVertex", "airFragment", [Self.format])
            gleam = try pipe("pageVertex", "gleamFragment", [CubeKit.hdr])
            letter = try pipe("letterVertex", "letterFragment", [Self.format], over: true)
            page = try pipe("pageVertex", "dawnFragment", both, into: 1)
            tile = try pipe("letterVertex", "letterTileFragment", both, over: true, into: 1)
            last = try pipe("pageVertex", "dawnLastFragment", both)
        } catch {
            Journal.problem(.drawing, error)
            return nil
        }
        let cards = (0..<people.count).map(Optional.some) + [nil]
        var pictures: [(Character, Int)] = []
        func row(_ text: String, _ size: Double, _ weight: Int, _ spread: Double) -> Row {
            let all = Self.line(text, 200, weight), letters = Array(text)
            var from = 0
            var middles: [Double?] = [], glyphs: [Int] = []
            for c in letters {
                from += c.utf16.count
                let end = CTLineGetOffsetForStringIndex(all, from, nil), own = CTLineGetTypographicBounds(Self.line(String(c), 200, weight), nil, nil, nil)
                middles.append(c.isWhitespace ? nil : (end - own / 2) / 200)
                let known = pictures.firstIndex { $0.0 == c && $0.1 == weight }
                if known == nil { pictures.append((c, weight)) }
                glyphs.append(known ?? pictures.count - 1)
            }
            return Row(middles: middles, width: CTLineGetTypographicBounds(all, nil, nil, nil) / 200, glyphs: glyphs, size: size, spread: spread)
        }
        words = cards.map { i in
            let w = people.words(of: i, in: language)
            return i == nil ? Words(role: nil, name: row(w.name, 46, 300, 0.05)) : Words(role: row(w.role, 23, 400, 0.10), name: row(w.name, 98, 200, 0.10))
        }
        said = cards.map { let w = people.words(of: $0, in: language); return $0 == nil ? w.name : "\(w.role): \(w.name)" }
        count = people.count
        guard let glyphs = Self.draw(pictures, kit) else { return nil }
        self.glyphs = glyphs
    }

    /// What VoiceOver reads out.
    func said(_ card: CubeDawn.Card) -> String { said[card.person ?? count] }

    /// The Mac's own letters, 100 the thinnest and 400 as usual: the named weights leave out the one between thin and light.
    private static func face(_ size: Double, _ weight: Int) -> CTFont {
        let usual = NSFont.systemFont(ofSize: size), look = CTFontDescriptorCreateWithAttributes([kCTFontVariationAttribute: [0x7767_6874: weight]] as CFDictionary)
        return CTFontCreateCopyWithAttributes(usual, size, nil, look)
    }
    private static func line(_ text: String, _ size: Double, _ weight: Int) -> CTLine {
        CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: face(size, weight), kCTForegroundColorAttributeName as NSAttributedString.Key: CGColor(gray: 1, alpha: 1)]))
    }
    /// Each letter once, large enough for a full screen.
    private static func draw(_ all: [(Character, Int)], _ kit: CubeKit) -> MTLTexture? {
        let side = 410, size = Double(side) / CubeDawn.pad, d = MTLTextureDescriptor()
        d.textureType = .type2DArray
        d.pixelFormat = .r8Unorm
        (d.width, d.height, d.arrayLength, d.mipmapLevelCount) = (side, side, all.count, 9)
        d.usage = .shaderRead
        guard let t = kit.device.makeTexture(descriptor: d), let b = kit.queue.makeCommandBuffer() else { return nil }
        for (i, (c, weight)) in all.enumerated() {
            guard let g = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue), let bytes = g.data else { return nil }
            g.setFillColor(gray: 0, alpha: 1)
            g.fill(CGRect(x: 0, y: 0, width: side, height: side))
            g.setShouldSmoothFonts(false)
            let line = line(String(c), size, weight)
            g.textPosition = CGPoint(x: (Double(side) - CTLineGetTypographicBounds(line, nil, nil, nil)) / 2, y: Double(side) * (1 - CubeDawn.foot))
            CTLineDraw(line, g)
            t.replace(region: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0, slice: i, withBytes: bytes, bytesPerRow: side, bytesPerImage: side * side)
        }
        guard let e = b.makeBlitCommandEncoder() else { return nil }
        e.generateMipmaps(for: t)
        e.endEncoding()
        b.commit()
        return t
    }

    /// The letters that are seen now. `sun`: where the light stands, in points.
    func letters(_ dawn: CubeDawn, in size: CGSize, sun: SIMD2<Double>) -> [Letter] {
        guard dawn.isRunning else { return [] }
        let b = dawn.bar, w = Double(size.width), h = Double(size.height), z = h / 740, isStill = dawn.isStill
        var all: [Letter] = []
        for (card, words) in zip(dawn.cards, words) where b >= card.from - 0.01 && b < card.to + 0.25 {
            let since = (b - card.from) * CubeDawn.bar, gone = max(0, (b - card.leaves) * CubeDawn.bar), up = (isStill ? 26 : 10 - since * 4.2) * z
            func put(_ r: Row, _ y: Double, _ tone: SIMD3<Double>, since: Double, gone: Double, strength: Double) {
                // A long name still has to stand in the window.
                let size = min(r.size * z, w * 0.8 / (r.width + r.spread * Double(r.middles.count)))
                let line = CubeDawn.Line(middles: r.middles.map { $0.map { $0 * size } }, width: r.width * size, size: size, spread: r.spread)
                for l in CubeDawn.letters(line, at: [w / 2, y * z + up], since: since, gone: gone, sun: sun, tone: tone, isStill: isStill, strength: strength) {
                    all.append(Letter(at: SIMD4(SIMD4(l.at.x / w, l.at.y / h, l.side / w, l.side / h)), ink: SIMD4(l.ink), more: [Float(l.blur), Float(l.behind), Float(r.glyphs[l.index]), 0]))
                }
            }
            if let role = words.role {
                put(role, 536, [0.52, 0.68, 1.08], since: since, gone: isStill ? gone : 0, strength: isStill ? 1 : dawn.share(from: card.leaves - 0.12, to: card.leaves + 0.12))
                put(words.name, 634, [1.02, 1.08, 1.2], since: since - (isStill ? 0 : 0.35), gone: gone, strength: 1)
            } else {
                put(words.name, 612, [1.05, 1.1, 1.2], since: since, gone: 0, strength: dawn.share(from: card.leaves, to: card.to))
            }
        }
        return all
    }
}

/// From the presses that ask for the light to the cube that shows it. The window may have to open first, and the cube to come home.
@MainActor final class DawnCall {
    static let shared = DawnCall()
    /// So many presses, and from this one on it is made ready.
    static let presses = 7, early = 4
    weak var canvas: CubeCanvas?
    private var kit: DawnKit?, language: Language?, until: Double?

    /// Made off the main thread: the first time after an update the chip needs a moment for its programs.
    func prepare(_ language: Language) {
        guard self.language != language, let of = CubeCanvas.kit else { return }
        (kit, self.language) = (nil, language)
        Task {
            let kit = await Task.detached(priority: .userInitiated) { Self.people.flatMap { DawnKit(of, $0, language) } }.value
            guard self.language == language else { return }
            self.kit = kit
            if kit == nil { forget() }
        }
    }
    nonisolated private static var people: People? {
        var url = Bundle.main.url(forResource: "people", withExtension: "json")
        #if DEBUG
        if url == nil { url = URL(filePath: "Resources/people.json") }
        #endif
        return url.flatMap { try? Data(contentsOf: $0) }.flatMap(People.init)
    }

    /// Waited for a few seconds and then forgotten, or it would come when nobody thinks of it any more.
    var isAsked: Bool {
        guard let until else { return false }
        if CACurrentMediaTime() < until { return true }
        forget()
        return false
    }
    func ask(_ language: Language) {
        prepare(language)
        until = CACurrentMediaTime() + 6
        canvas?.wake()
    }
    /// Once, and only when it is ready.
    func take() -> DawnKit? {
        guard isAsked, let kit else { return nil }
        (self.kit, language, until) = (nil, nil, nil)
        return kit
    }
    func forget() {
        guard language != nil || until != nil else { return }
        (kit, language, until) = (nil, nil, nil)
        Music.shared.dawnIsNear(false)
    }
}

extension AppModel {
    /// Nothing is under way, and the cube waits on its page or could.
    var isCalm: Bool { working == 0 && [.start, .found, .free].contains(cubeStage) && !isWelcome && !updates.isShown && !feedback.isShown && !NSApp.windows.contains { $0.attachedSheet != nil } }
}
