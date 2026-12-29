import AppKit
import CubeamCore
import Metal

/// The pictures of the apps on the cube, one upon the other, each in its own colours and without the margin around it. Under each lies its ground alone, clear where it has none. Made once and never written again, so the chip may still be drawing the last one.
struct AppSheet: @unchecked Sendable {
    /// `look`: icons change with the theme of the Mac.
    struct Key: Equatable, Sendable { let paths: Set<String>, look: Int }
    let colors: MTLTexture
    /// Which layer has the picture of the app that lies there. One without a picture of its own is not here: its tile stays plain.
    var layers: [String: Int] = [:]

    static let side = 128
    /// How large a picture without a ground of its own is on its tile. One with a ground takes the whole of it.
    private static let bare = 0.9
    private struct Picture: @unchecked Sendable { let path: String, image: CGImage }

    static func blank(_ device: MTLDevice) -> AppSheet? { texture(device, 1, side: 1).map { AppSheet(colors: $0) } }

    @MainActor static func make(_ key: Key, _ kit: CubeKit) async -> AppSheet? {
        var all: [Picture] = []
        for path in key.paths.sorted() {
            if let i = await AppPictures.image(PictureSource(bundles: [path], symbol: ""), points: side * 5 / 8) { all.append(Picture(path: path, image: i)) }
        }
        guard !all.isEmpty else { return kit.blank }
        let found = all
        return await Task.detached(priority: .userInitiated) { draw(found, kit) }.value
    }

    private static func texture(_ device: MTLDevice, _ count: Int, side: Int) -> MTLTexture? {
        let d = MTLTextureDescriptor()
        d.textureType = .type2DArray
        d.pixelFormat = .rgba8Unorm_srgb
        (d.width, d.height, d.arrayLength) = (side, side, count)
        // Down to four points: smaller than that no tile is ever seen.
        d.mipmapLevelCount = side > 4 ? 6 : 1
        d.usage = .shaderRead
        return device.makeTexture(descriptor: d)
    }

    private static func draw(_ all: [Picture], _ kit: CubeKit) -> AppSheet? {
        guard let colors = texture(kit.device, all.count * 2, side: side) else { return nil }
        var sheet = AppSheet(colors: colors)
        let region = MTLRegionMake2D(0, 0, side, side)
        for (n, one) in all.enumerated() {
            guard let whole = points(of: one.image), let edge = PictureEdge.square(whole, side: side), var bytes = points(of: one.image, cut: edge) else { continue }
            let ground = PictureGround(bytes, side: side)
            if let ground { bytes = ground.face } else if let small = points(of: one.image, cut: edge, share: bare) { bytes = small }
            // The chip mixes neighbouring points as light, so what is half clear has to be dimmed as light too, or a dark line would stand around the picture.
            for at in stride(from: 0, to: bytes.count, by: 4) where bytes[at + 3] > 0 && bytes[at + 3] < 255 {
                let a = Double(bytes[at + 3]) / 255
                for c in at..<at + 3 { bytes[c] = UInt8((pow(pow(Double(bytes[c]) / 255, 2.2) * a, 1 / 2.2) * 255).rounded()) }
            }
            for (layer, points) in [(n * 2, bytes), (n * 2 + 1, ground?.sides ?? [UInt8](repeating: 0, count: bytes.count))] {
                points.withUnsafeBytes { colors.replace(region: region, mipmapLevel: 0, slice: layer, withBytes: $0.baseAddress!, bytesPerRow: side * 4, bytesPerImage: side * side * 4) }
            }
            sheet.layers[one.path] = n * 2
        }
        guard let b = kit.queue.makeCommandBuffer(), let e = b.makeBlitCommandEncoder() else { return nil }
        e.generateMipmaps(for: colors)
        e.endEncoding()
        b.commit()
        return sheet
    }

    /// Four bytes a point, red first, and the colours as they are: what `CGContext` gives is dimmed by what shines through.
    /// `cut`: only that part of it, over `share` of the picture and in its middle. A point is left free all around, so that its edge stays smooth.
    private static func points(of image: CGImage, cut: (x: Double, y: Double, side: Double)? = nil, share: Double = 1) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: side * side * 4), at = CGRect(x: 0, y: 0, width: side, height: side)
        if let cut {
            let large = Double(side - 2) * share / cut.side, whole = Double(side) * large, free = (Double(side) - cut.side * large) / 2
            // Core Graphics counts from below.
            at = CGRect(x: free - cut.x * large, y: Double(side) - free + cut.y * large - whole, width: whole, height: whole)
        }
        let isDrawn = bytes.withUnsafeMutableBytes { p in
            guard let c = CGContext(data: p.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.interpolationQuality = .high
            c.draw(image, in: at)
            return true
        }
        guard isDrawn else { return nil }
        for at in stride(from: 0, to: bytes.count, by: 4) where bytes[at + 3] > 0 && bytes[at + 3] < 255 {
            for c in at..<at + 3 { bytes[c] = UInt8(min(255, Int(bytes[c]) * 255 / Int(bytes[at + 3]))) }
        }
        return bytes
    }
}
