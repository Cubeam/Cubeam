import AppKit
import CubeamCore
import Metal

/// The pictures of the apps on the cube, one upon the other: each as it is, and what is drawn in it for the ink of the cube. Made once and never written again, so the chip may still be drawing the last one.
struct AppSheet: @unchecked Sendable {
    /// `look`: icons change with the theme of the Mac.
    struct Key: Equatable, Sendable { let paths: Set<String>, look: Int }
    let colors, inks: MTLTexture
    /// Which layer has the picture of the app that lies there. One without a picture of its own is not here: its tile stays plain.
    var layers: [String: Int] = [:]

    private static let side = 128
    private struct Picture: @unchecked Sendable { let path: String, image: CGImage }

    static func blank(_ device: MTLDevice) -> AppSheet? {
        guard let colors = texture(device, .rgba8Unorm_srgb, 1, side: 1), let inks = texture(device, .r8Unorm, 1, side: 1) else { return nil }
        return AppSheet(colors: colors, inks: inks)
    }

    @MainActor static func make(_ key: Key, _ kit: CubeKit) async -> AppSheet? {
        var all: [Picture] = []
        for path in key.paths.sorted() {
            if let i = await AppPictures.image(PictureSource(bundles: [path], symbol: ""), points: side / 2) { all.append(Picture(path: path, image: i)) }
        }
        guard !all.isEmpty else { return kit.blank }
        let found = all
        return await Task.detached(priority: .userInitiated) { draw(found, kit) }.value
    }

    private static func texture(_ device: MTLDevice, _ format: MTLPixelFormat, _ count: Int, side: Int) -> MTLTexture? {
        let d = MTLTextureDescriptor()
        d.textureType = .type2DArray
        d.pixelFormat = format
        (d.width, d.height, d.arrayLength) = (side, side, count)
        // Down to four points: smaller than that no tile is ever seen.
        d.mipmapLevelCount = side > 4 ? 6 : 1
        d.usage = .shaderRead
        return device.makeTexture(descriptor: d)
    }

    private static func draw(_ all: [Picture], _ kit: CubeKit) -> AppSheet? {
        guard let colors = texture(kit.device, .rgba8Unorm_srgb, all.count, side: side), let inks = texture(kit.device, .r8Unorm, all.count, side: side) else { return nil }
        var sheet = AppSheet(colors: colors, inks: inks)
        let region = MTLRegionMake2D(0, 0, side, side)
        for (n, one) in all.enumerated() {
            guard var bytes = points(of: one.image) else { continue }
            let ink = PictureInk.cut(bytes, side: side)
            // The chip mixes neighbouring points as light, so what is half clear has to be dimmed as light too, or a dark line would stand around the picture.
            for at in stride(from: 0, to: bytes.count, by: 4) where bytes[at + 3] > 0 && bytes[at + 3] < 255 {
                let a = Double(bytes[at + 3]) / 255
                for c in at..<at + 3 { bytes[c] = UInt8((pow(pow(Double(bytes[c]) / 255, 2.2) * a, 1 / 2.2) * 255).rounded()) }
            }
            bytes.withUnsafeBytes { colors.replace(region: region, mipmapLevel: 0, slice: n, withBytes: $0.baseAddress!, bytesPerRow: side * 4, bytesPerImage: side * side * 4) }
            ink.withUnsafeBytes { inks.replace(region: region, mipmapLevel: 0, slice: n, withBytes: $0.baseAddress!, bytesPerRow: side, bytesPerImage: side * side) }
            sheet.layers[one.path] = n
        }
        guard let b = kit.queue.makeCommandBuffer(), let e = b.makeBlitCommandEncoder() else { return nil }
        e.generateMipmaps(for: colors)
        e.generateMipmaps(for: inks)
        e.endEncoding()
        b.commit()
        return sheet
    }

    /// Four bytes a point, red first, and the colours as they are: what `CGContext` gives is dimmed by what shines through.
    private static func points(of image: CGImage) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        let isDrawn = bytes.withUnsafeMutableBytes { p in
            guard let c = CGContext(data: p.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.interpolationQuality = .high
            c.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard isDrawn else { return nil }
        for at in stride(from: 0, to: bytes.count, by: 4) where bytes[at + 3] > 0 && bytes[at + 3] < 255 {
            for c in at..<at + 3 { bytes[c] = UInt8(min(255, Int(bytes[c]) * 255 / Int(bytes[at + 3]))) }
        }
        return bytes
    }
}
