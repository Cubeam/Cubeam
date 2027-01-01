import CubeamCore
import Foundation
import Metal
import simd

/// What it takes to draw the intro. macOS translates the shader the first time, so it is made off the main thread.
struct IntroKit: @unchecked Sendable {
    let device: MTLDevice, queue: MTLCommandQueue
    fileprivate let glass, plate, dust, box, shade, bright, small, large, nearRays, rays, last: MTLRenderPipelineState
    fileprivate let near, all: MTLDepthStencilState
    fileprivate let corners, index, pieces: MTLBuffer, indexCount: Int
    fileprivate static let samples = 4, pieceCount = IntroFilm.pieces.count / 12

    /// The home page of the app is drawn on the same queue, so that it is always ready before it is needed.
    init?(_ cube: CubeKit) {
        (device, queue) = (cube.device, cube.queue)
        let device = device
        do {
            let library = try device.makeLibrary(source: introShaderSource, options: nil)
            func pipe(_ vertex: String, _ fragment: String?, _ format: MTLPixelFormat, isSolid: Bool = false, over: MTLBlendFactor? = nil) throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: vertex)
                if let fragment {
                    d.fragmentFunction = library.makeFunction(name: fragment)
                    d.colorAttachments[0].pixelFormat = format
                }
                if isSolid || fragment == nil { d.depthAttachmentPixelFormat = .depth32Float }
                if isSolid { d.rasterSampleCount = Self.samples }
                if let over, let c = d.colorAttachments[0] {
                    c.isBlendingEnabled = true
                    (c.sourceRGBBlendFactor, c.sourceAlphaBlendFactor, c.destinationRGBBlendFactor, c.destinationAlphaBlendFactor) = (.one, .one, over, over)
                }
                return try device.makeRenderPipelineState(descriptor: d)
            }
            glass = try pipe("pageVertex", "glassFragment", CubeKit.solidFormat, isSolid: true)
            plate = try pipe("plateVertex", "plateFragment", CubeKit.solidFormat, isSolid: true, over: .oneMinusSourceAlpha)
            dust = try pipe("dustVertex", "dustFragment", CubeKit.solidFormat, isSolid: true, over: .one)
            box = try pipe("boxVertex", "boxFragment", CubeKit.solidFormat, isSolid: true)
            shade = try pipe("shadeVertex", nil, .invalid)
            bright = try pipe("pageVertex", "brightFragment", CubeKit.hdr)
            small = try pipe("pageVertex", "smallFragment", CubeKit.hdr)
            large = try pipe("pageVertex", "largeFragment", CubeKit.hdr)
            nearRays = try pipe("pageVertex", "nearRaysFragment", CubeKit.hdr)
            rays = try pipe("pageVertex", "raysFragment", CubeKit.hdr)
            last = try pipe("pageVertex", "lastFragment", CubeKit.screen)
        } catch {
            Journal.problem(.drawing, error)
            return nil
        }
        func depth(_ compare: MTLCompareFunction, writes: Bool) -> MTLDepthStencilState? {
            let d = MTLDepthStencilDescriptor()
            (d.depthCompareFunction, d.isDepthWriteEnabled) = (compare, writes)
            return device.makeDepthStencilState(descriptor: d)
        }
        // Seen this large, the edges are a little rounder than in the app.
        let mesh = CubeKit.roundBox(turns: 5, isCrossed: true), pieces = IntroFilm.pieces
        guard let near = depth(.less, writes: true), let all = depth(.always, writes: false), let corners = device.makeBuffer(bytes: mesh.corners, length: mesh.corners.count * 4),
              let index = device.makeBuffer(bytes: mesh.index, length: mesh.index.count * 2), let buffer = device.makeBuffer(bytes: pieces, length: pieces.count * 4) else { return nil }
        (self.near, self.all, self.corners, self.index, indexCount, self.pieces) = (near, all, corners, index, mesh.index.count, buffer)
    }

    func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, onTile: Bool = false, isShared: Bool = false) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: max(2, w), height: max(2, h), mipmapped: false)
        if onTile { d.textureType = .type2DMultisample; d.sampleCount = Self.samples }
        d.usage = onTile ? .renderTarget : [.renderTarget, .shaderRead]
        d.storageMode = onTile ? .memoryless : isShared ? .shared : .private
        return device.makeTexture(descriptor: d)
    }
    func grains(_ o: IntroOpening) -> MTLBuffer? { let d = o.dust(); return device.makeBuffer(bytes: d, length: d.count * 4) }
}

/// What one size of the picture is drawn on. Another size needs another one, and it is made aside.
struct IntroPaper: @unchecked Sendable {
    let w: Int, h: Int
    fileprivate let many, depth, main, shadow, nearRays, rays: MTLTexture, down, up: [MTLTexture]

    init?(_ kit: IntroKit, _ w: Int, _ h: Int) {
        guard let many = kit.texture(CubeKit.solidFormat, w, h, onTile: true), let depth = kit.texture(.depth32Float, w, h, onTile: true), let main = kit.texture(CubeKit.solidFormat, w, h), let shadow = kit.texture(.depth32Float, 2048, 2048), let nearRays = kit.texture(CubeKit.hdr, w >> 2, h >> 2), let rays = kit.texture(CubeKit.hdr, w >> 2, h >> 2) else { return nil }
        (self.w, self.h, self.many, self.depth, self.main, self.shadow, self.nearRays, self.rays) = (w, h, many, depth, main, shadow, nearRays, rays)
        down = (1...6).compactMap { kit.texture(CubeKit.hdr, w >> $0, h >> $0) }
        up = (1...5).compactMap { kit.texture(CubeKit.hdr, w >> $0, h >> $0) }
        guard down.count == 6, up.count == 5 else { return nil }
    }
}

/// Draws one moment of the intro.
final class IntroRenderer: @unchecked Sendable {
    let kit: IntroKit, place: IntroFilm.Place, isDark: Bool
    var paper: IntroPaper
    /// The home page as the app itself draws it. Only needed once the light climbs.
    var home: MTLTexture?
    /// The pointer in heights of the screen from its middle, and how strongly it was moved just now.
    var pointer = SIMD3<Double>()
    private var opening: IntroOpening?, dust: MTLBuffer?

    init(_ kit: IntroKit, _ paper: IntroPaper, _ place: IntroFilm.Place, isDark: Bool) { (self.kit, self.paper, self.place, self.isDark) = (kit, paper, place, isDark) }

    /// What the drop of light meets. Nothing is there until it falls.
    func meet(_ o: IntroOpening, _ grains: MTLBuffer?) { (opening, dust) = (o, grains) }

    private func scene(_ time: Double, _ m: IntroFilm.Moment) -> [Float] {
        typealias V3 = SIMD3<Double>
        let aspect = Double(paper.w) / Double(paper.h), lens = tan(12 * Double.pi / 180), near = 4.0, far = 80.0, t = place.tall
        func rows(_ x: V3, _ y: V3, _ z: V3, _ w: V3?, _ o: V3, _ kx: Double, _ ky: Double, _ kz: Double, _ shift: Double) -> [Double] {
            (0..<4).flatMap { i -> [Double] in
                func g(_ v: V3) -> Double { i < 3 ? v[i] : -simd_dot(v, o) }
                return [g(x) * kx, g(y) * ky, g(z) * kz + (i == 3 ? shift : 0), w.map(g) ?? (i == 3 ? 1 : 0)]
            }
        }
        // The window need not stand in the middle of the screen: the whole picture goes there while it draws together.
        let way = SIMD2(place.middle.x, place.middle.y) / t * m.window
        var all = rows(m.right, m.up, m.ahead, m.ahead, m.eye, m.zoom / (lens * aspect), m.zoom / lens, (far + near) / (far - near), -2 * far * near / (far - near))
        for i in 0..<4 {
            all[i * 4] += 2 * way.x / aspect * all[i * 4 + 3]
            all[i * 4 + 1] += (2 * place.up / t * m.window + 2 * way.y) * all[i * 4 + 3]
        }
        let sun = simd_normalize(V3(-0.30, 0.62, 0.725)), z = -sun, x = simd_normalize(V3(-z.z, 0, z.x)), y = simd_cross(x, z)
        all += rows(x, y, z, nil, V3(0, 0, -2.5), 1 / 11.0, 1 / 11.0, 1 / 16.0, 0)
        all += [m.eye.x, m.eye.y, m.eye.z, 0, sun.x, sun.y, sun.z, m.mirrors]
        all += [Double(paper.w), Double(paper.h), time, m.dark]
        all += [m.run, m.gap, m.joint, m.seam, m.round, m.rest, m.hop, m.plates, m.glow, 0.85, m.bloom, 0]
        all += opening?.values(time, pointer: pointer) ?? [Double](repeating: 0, count: 12)
        all += [place.window.width / t / 2, place.window.height / t / 2, place.corner / t, home == nil ? 0 : m.climb, way.x, way.y, m.window, isDark ? 0 : 1, m.aim.x, m.aim.y, m.aim.z, 0, m.burst, m.wave, m.waves, 0]
        all += opening?.edges(time) ?? [Double](repeating: 0, count: (IntroOpening.most + 1) * 8)
        all += IntroFilm.plates(time, aspect)
        return all.map(Float.init)
    }

    func draw(_ time: Double, to target: MTLTexture, with b: MTLCommandBuffer) {
        let m = IntroFilm.at(time, place), scene = scene(time, m), p = paper
        guard let numbers = kit.device.makeBuffer(bytes: scene, length: scene.count * 4) else { return }
        func give(_ e: MTLRenderCommandEncoder) {
            e.setVertexBuffer(numbers, offset: 0, index: 2)
            e.setFragmentBuffer(numbers, offset: 0, index: 2)
        }
        func boxes(_ e: MTLRenderCommandEncoder, _ count: Int) {
            e.setVertexBuffer(kit.corners, offset: 0, index: 0)
            e.drawIndexedPrimitives(type: .triangle, indexCount: kit.indexCount, indexType: .uint16, indexBuffer: kit.index, indexBufferOffset: 0, instanceCount: count)
        }
        func cube(_ e: MTLRenderCommandEncoder, _ pipe: MTLRenderPipelineState) {
            e.setRenderPipelineState(pipe)
            e.setDepthStencilState(kit.near)
            e.setFrontFacing(.counterClockwise)
            e.setCullMode(.back)
            e.setVertexBuffer(kit.pieces, offset: 0, index: 1)
            boxes(e, IntroKit.pieceCount)
        }
        if m.isCube {
            let d = MTLRenderPassDescriptor()
            d.depthAttachment.texture = p.shadow
            d.depthAttachment.loadAction = .clear
            d.depthAttachment.clearDepth = 1
            d.depthAttachment.storeAction = .store
            if let e = b.makeRenderCommandEncoder(descriptor: d) {
                give(e)
                cube(e, kit.shade)
                e.endEncoding()
            }
        }
        let d = MTLRenderPassDescriptor()
        d.colorAttachments[0].texture = p.many
        d.colorAttachments[0].resolveTexture = p.main
        d.colorAttachments[0].loadAction = .dontCare
        d.colorAttachments[0].storeAction = .multisampleResolve
        d.depthAttachment.texture = p.depth
        d.depthAttachment.loadAction = .clear
        d.depthAttachment.clearDepth = 1
        d.depthAttachment.storeAction = .dontCare
        if let e = b.makeRenderCommandEncoder(descriptor: d) {
            give(e)
            e.setRenderPipelineState(kit.glass)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            if m.isCube {
                e.setFragmentTexture(p.shadow, index: 0)
                cube(e, kit.box)
            } else if time > IntroFilm.parts - 0.5 {
                // Each plate twice, its far walls and then its near ones. The shader drops the others.
                e.setRenderPipelineState(kit.plate)
                e.setDepthStencilState(kit.all)
                e.setFrontFacing(.counterClockwise)
                e.setCullMode(.none)
                boxes(e, 2 * IntroFilm.plates.count)
            }
            if let dust, time > IntroOpening.hits, time < IntroFilm.parts + 4.2 {
                e.setRenderPipelineState(kit.dust)
                e.setDepthStencilState(kit.all)
                e.setCullMode(.none)
                e.setVertexBuffer(dust, offset: 0, index: 0)
                e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: IntroOpening.grains)
            }
            e.endEncoding()
        }
        func pass(_ pipe: MTLRenderPipelineState, _ to: MTLTexture, _ from: [MTLTexture?]) {
            let d = MTLRenderPassDescriptor()
            d.colorAttachments[0].texture = to
            d.colorAttachments[0].loadAction = .dontCare
            d.colorAttachments[0].storeAction = .store
            guard let e = b.makeRenderCommandEncoder(descriptor: d) else { return }
            give(e)
            e.setRenderPipelineState(pipe)
            for (i, t) in from.enumerated() { e.setFragmentTexture(t, index: i) }
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            e.endEncoding()
        }
        pass(kit.bright, p.down[0], [p.main])
        for i in 1..<6 { pass(kit.small, p.down[i], [p.down[i - 1]]) }
        for i in (0..<5).reversed() { pass(kit.large, p.up[i], [p.down[i], i == 4 ? p.down[5] : p.up[i + 1]]) }
        // The light of the joints, drawn out away from the middle of the cube. Only the burst has it.
        if m.burst > 0.004 {
            pass(kit.nearRays, p.nearRays, [p.down[1]])
            pass(kit.rays, p.rays, [p.nearRays])
        }
        pass(kit.last, target, [p.main, p.up[0], home ?? p.main, p.rays])
    }
}
