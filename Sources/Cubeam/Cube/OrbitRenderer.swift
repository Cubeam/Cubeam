import CubeamCore
import Metal
import QuartzCore
import simd

/// Draws the disk map: cubes on their orbits and the light that runs between their seams, over the whole window and in the room of the cube.
@MainActor final class OrbitRenderer {
    let digits: OrbitDigits
    /// How everything stands in the main window, and the names of the last picture.
    let body = OrbitBody()
    private(set) var names: [OrbitBody.Name] = []
    private let kit: OrbitKit
    private let shade: MTLTexture, ring: MTLBuffer
    private static let slots = 3, slot = 96 * 1024
    private var turn = 0
    private var color, resolve, depth, soft: MTLTexture?
    private var glow: [MTLTexture] = []
    /// How long the chip has worked on the last picture that was waited for.
    private(set) var spent = 0.0

    /// What a picture is made of. All of it, but for measuring. `half` draws the light of the middle at half the size: nobody sees it, and it takes a third less power.
    struct Parts: OptionSet { let rawValue: Int; static let light = Parts(rawValue: 1), glow = Parts(rawValue: 2), shadow = Parts(rawValue: 4), numbers = Parts(rawValue: 8), half = Parts(rawValue: 16), all: Parts = [.light, .glow, .shadow, .numbers] }
    var parts: Parts = [.all, .half]

    init?(_ kit: OrbitKit) {
        let device = kit.cube.device, m = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth16Unorm, width: 1024, height: 1024, mipmapped: false)
        m.usage = [.renderTarget, .shaderRead]
        m.storageMode = .private
        guard let shade = device.makeTexture(descriptor: m), let digits = OrbitDigits(kit.cube), let ring = device.makeBuffer(length: Self.slots * Self.slot, options: [.storageModeShared, .cpuCacheModeWriteCombined]) else { return nil }
        (self.kit, self.shade, self.digits, self.ring) = (kit, shade, digits, ring)
    }

    /// What is only needed while the map is on screen.
    func letGo() { (color, resolve, depth, soft, glow) = (nil, nil, nil, nil, []) }
    var isFurnished: Bool { resolve != nil }

    func draw(room: CubeScene, isDark: Bool, to target: MTLTexture, drawable: (any CAMetalDrawable)?, isResizing: Bool, waits: Bool) {
        guard let now = body.scene() else { return }
        names = now.names
        if !waits { digits.prepare(body.numbers) }
        draw(now.scene, now.eye, room: room, isDark: isDark, to: target, drawable: drawable, isResizing: isResizing, waits: waits)
    }

    private func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, samples: Int = 1) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: max(1, w), height: max(1, h), mipmapped: false)
        if samples > 1 { d.textureType = .type2DMultisample; d.sampleCount = samples }
        d.usage = samples > 1 ? .renderTarget : [.renderTarget, .shaderRead]
        d.storageMode = samples > 1 ? .memoryless : .private
        return kit.cube.device.makeTexture(descriptor: d)
    }
    private func fit(_ w: Int, _ h: Int) {
        guard resolve?.width != w || resolve?.height != h else { return }
        color = texture(CubeKit.solidFormat, w, h, samples: CubeKit.samples)
        depth = texture(OrbitKit.depth, w, h, samples: CubeKit.samples)
        resolve = texture(CubeKit.solidFormat, w, h)
        soft = texture(CubeKit.solidFormat, (w + 1) / 2, (h + 1) / 2)
        glow = (1...5).compactMap { texture(CubeKit.hdr, w >> $0, h >> $0) }
    }

    // MARK: What stands there

    /// One cube with everything that belongs to it. `mark` is 1 for the one in the middle.
    private struct Part { var first: Int, count: Int, mark: UInt32, ray: Int? = nil, trail: Int? = nil }
    private struct Things { var boxes: [CubeBox] = [], lamps: [CubeLamp] = [], parts: [Part] = [], light: [SIMD4<Float>] = [] }

    private func things(_ s: OrbitScene, _ eye: OrbitEye, _ scale: Float, _ isDark: Bool, now: Bool) -> Things {
        var all = Things(), bodies: [SIMD4<Float>] = [], warm: [SIMD4<Float>] = [], rings: [SIMD4<Float>] = [], own: [SIMD4<Float>] = [], stops: [SIMD4<Float>] = []
        let distance = Float(Orbits.distance), lid = Float(Orbits.lid)
        /// Half its edge as it lies in the plane.
        func half(_ c: OrbitCube) -> Float { c.edge / 2 * (distance - simd_dot(c.at, DaysBody.sight)) / distance }
        if s.core.edge > 0.02 { add(s.core, isCore: true, eye, isDark, now, &all); all.parts.append(Part(first: 0, count: all.boxes.count, mark: 1)) }
        for c in s.cubes where c.edge > 0.012 {
            let from = all.boxes.count
            var ray: Int?, trail: Int?
            if c.edge > 0.05, bodies.count < 16 {
                if !c.isShut { ray = bodies.count }
                bodies.append([c.flat.x, c.flat.y, half(c), c.ray])
                warm.append([c.heat, c.edge, 0, 0])
            }
            if c.radius > 0.4, rings.count < 12 {
                trail = rings.count
                rings.append([c.radius, c.angle + Float(s.plane.turn), half(c), c.trail])
                own.append([c.isShut ? 0 : c.wake, c.heat, c.edge, 0])
                stops.append(c.stop)
            }
            add(c, isCore: false, eye, isDark, now, &all)
            all.parts.append(Part(first: from, count: all.boxes.count - from, mark: UInt32(all.parts.count + 2), ray: ray, trail: trail))
        }
        let w = Float(eye.size.width), h = Float(eye.size.height), names = s.names.prefix(12).map { SIMD4(Float($0.midX), Float($0.midY), Float($0.width / 2), Float($0.height / 2)) * scale }
        let x = SIMD3<Float>(s.plane.x), y = SIMD3<Float>(s.plane.y), z = SIMD3<Float>(s.plane.z), up = DaysBody.right * z.x + DaysBody.up * z.y + DaysBody.sight * z.z
        // By day the light is a deep blue, or it would be lost on white.
        all.light = [
            SIMD4(x, 0), SIMD4(y, 0), SIMD4(z, 0), [eye.away, eye.near, eye.far, distance],
            [eye.unit / w * 2, eye.unit / h * 2, Float(eye.middle.x) / w * 2 - 1, 1 - Float(eye.middle.y) / h * 2],
            [max(s.core.edge, 0.3) / 2, s.star, isDark ? 0.42 : 0.55, isDark ? 0.30 : 0.62],
            isDark ? [0.16, 0.44, 1.15, 1] : [0.02, 0.16, 0.90, 1], isDark ? [0.02, 0.10, 0.52, 0] : [0.22, 0.42, 0.98, 1.1], isDark ? [0.46, 0.84, 1.75, 0] : [0.62, 0.86, 1.0, 0],
            isDark ? [0.75, 1.5, 3.4, s.star] : [0.55, 0.85, 1.7, s.star], SIMD4(up, isDark ? 1 : 0.8),
            [lid, (1 - lid * lid).squareRoot() / lid, 3 / (eye.unit * scale), 0], SIMD4(s.wave.x, s.wave.y, 0, 0), [Float(bodies.count), Float(rings.count), Float(names.count), 0],
        ]
        for (list, room) in [(bodies, 16), (warm, 16), (rings, 12), (own, 12), (stops, 12), (names, 12)] { all.light += list + [SIMD4<Float>](repeating: .zero, count: room - list.count) }
        return all
    }

    /// What can be entered has two halves with light between them; what cannot is of one piece.
    private func add(_ c: OrbitCube, isCore: Bool, _ eye: OrbitEye, _ isDark: Bool, _ now: Bool, _ all: inout Things) {
        let e = c.edge, day: Float = isDark ? 0 : 1 - c.blue, white = CubeScene.ink(isDark ? 0x43517a : 0xe9f0ff), rest = CubeScene.ink(isDark ? 0x364265 : 0xd3dff8), blue = CubeScene.ink(0x1c4fd6)
        var shell = c.isRest ? rest : white
        shell += (blue - shell) * c.blue
        let r = OrbitCube.round(e), ink = SIMD4(shell, e < 0.30 ? 6 : 0), cut: SIMD4<Float> = [day, 0, isCore ? 0 : 1 - c.blue, 0]
        var root = float4x4(eye.turn(at: c.at))
        root.columns.3 = SIMD4(c.at, 1)
        func at(_ x: Float, _ y: Float, _ z: Float) -> float4x4 {
            var m = root
            m.columns.3 = root * SIMD4(x, y, z, 1)
            return m
        }
        var mark: SIMD4<Float> = [-1, 0, 0, 0]
        if !c.number.isEmpty, c.ink > 0.01, parts.contains(.numbers), let page = digits.page(c.number, now: now) {
            mark = [-2 - Float(page.at), c.ink, c.isShut && c.blue <= 0 ? 0 : c.blue > 0 ? 1 + c.blue : c.wake, page.em]
        }
        guard !c.isShut, e >= 0.07, c.wake > 0.02 else {
            all.boxes.append(CubeBox(place: root, half: [e / 2, e / 2, e / 2, r], ink: ink, more: [0, 0, 0, c.heat * 0.10], mark: mark, cut: cut))
            return
        }
        let seam = max(0.10 * e, 1.7 / eye.unit) * c.wake, gap = seam + c.open * e, high = (e - seam) / 2, glow = ((isDark ? 0.55 : 0.95) + 0.45 * c.heat + 0.5 * c.open) * c.wake, deep = (gap + high) / 2
        all.boxes.append(CubeBox(place: at(0, deep, 0), half: [e / 2, high / 2, e / 2, r], ink: ink, more: [8, glow, 1 / e, c.heat * 0.10], mark: mark, cut: cut))
        if c.holdsMany {
            // One lid over four small cubes.
            let g = max(1.5 / eye.unit, 0.055 * e) * c.wake, side = (e - g) / 4
            for x: Float in [-1, 1] { for z: Float in [-1, 1] {
                all.boxes.append(CubeBox(place: at(x * (side + g / 2), -deep, z * (side + g / 2)), half: [side, high / 2, side, min(0.02, r)], ink: SIMD4(shell, 0), more: [4, glow, -1 / e, 0], cut: cut))
            } }
            for size in [SIMD3(e * 0.97, high * 0.92, g), SIMD3(g, high * 0.92, e * 0.97)] { all.lamps.append(CubeLamp(place: at(0, -gap / 2 - high * 0.96, 0), size: SIMD4(size, 0), at: [0, 0, 0, high], act: [0.7 * c.wake, 0, 0, 0])) }
        } else {
            all.boxes.append(CubeBox(place: at(0, -deep, 0), half: [e / 2, high / 2, e / 2, r], ink: ink, more: [4, glow, -1 / e, 0], cut: cut))
        }
        all.lamps.append(CubeLamp(place: at(0, -gap / 2, 0), size: [e * 0.93, gap, e * 0.93, 0], at: [0, 0, 0, gap], act: [((isDark ? 0.62 : 0.95) + 0.3 * c.heat + 0.15 * c.open) * c.wake, 0, 0, 0]))
    }

    // MARK: One picture

    /// `room`: the lamps, the sun and the sky of the cube, which this scene stands in too.
    func draw(_ s: OrbitScene, _ eye: OrbitEye, room: CubeScene, isDark: Bool, to target: MTLTexture, drawable: (any CAMetalDrawable)? = nil, isResizing: Bool = false, waits: Bool = false) {
        let w = target.width, h = target.height, scale = Float(w) / Float(max(1, eye.size.width)), cube = kit.cube
        fit(w, h)
        var scene = room
        scene.view = eye.view
        scene.eye = SIMD4(eye.eye, 1)
        scene.sunView = Self.sunView(room)
        (scene.toRoot, scene.toInside, scene.toLayer) = (matrix_identity_float4x4, matrix_identity_float4x4, matrix_identity_float4x4)
        (scene.seam, scene.cleft, scene.night, scene.deep.w) = (.zero, .zero, [0, 1, 0, 0], 1)
        scene.stage = [0, 0, Float(w), Float(h)]
        scene.window = [Float(w), Float(h), parts.contains(.glow) ? isDark ? 0.36 : 0.27 : 0, 0]
        let all = things(s, eye, scale, isDark, now: waits)
        guard let b = cube.queue.makeCommandBuffer(), let color, let depth, let resolve, glow.count == 5 else { return }
        digits.finish(b)
        turn = (turn + 1) % Self.slots
        var used = turn * Self.slot
        func keep<T>(_ list: [T]) -> Int {
            let at = used
            list.withUnsafeBytes { bytes in
                guard let from = bytes.baseAddress, !bytes.isEmpty else { return }
                ring.contents().advanced(by: at).copyMemory(from: from, byteCount: bytes.count)
                used += (bytes.count + 255) & ~255
            }
            return at
        }
        let sceneAt = keep([scene]), boxesAt = keep(all.boxes), lampsAt = keep(all.lamps), lightAt = keep(all.light)
        // Half as large, the names lie at half as many points.
        let isHalf = parts.contains(.half) && parts.contains(.light) && all.light[5].y > 0.01, smallAt = isHalf ? keep(all.light.dropLast(12) + all.light.suffix(12).map { $0 / 2 }) : 0
        func box(_ e: MTLRenderCommandEncoder, _ from: Int, _ count: Int) {
            guard count > 0 else { return }
            e.drawIndexedPrimitives(type: .triangle, indexCount: cube.indexCount, indexType: .uint16, indexBuffer: cube.index, indexBufferOffset: 0, instanceCount: count, baseVertex: 0, baseInstance: from)
        }

        let low = MTLRenderPassDescriptor()
        low.depthAttachment.texture = shade
        (low.depthAttachment.loadAction, low.depthAttachment.storeAction, low.depthAttachment.clearDepth) = (.clear, .store, 1)
        if let e = b.makeRenderCommandEncoder(descriptor: low) {
            if parts.contains(.shadow) {
                e.setRenderPipelineState(cube.shadow)
                e.setDepthStencilState(cube.near)
                e.setDepthBias(1, slopeScale: 1.5, clamp: 0.01)
                e.setVertexBuffer(cube.corners, offset: 0, index: 0)
                e.setVertexBuffer(ring, offset: boxesAt, index: 1)
                e.setVertexBuffer(ring, offset: sceneAt, index: 2)
                box(e, 0, all.boxes.count)
            }
            e.endEncoding()
        }

        if isHalf, let soft {
            let p = MTLRenderPassDescriptor()
            p.colorAttachments[0].texture = soft
            (p.colorAttachments[0].loadAction, p.colorAttachments[0].storeAction, p.colorAttachments[0].clearColor) = (.clear, .store, MTLClearColorMake(0, 0, 0, 0))
            if let e = b.makeRenderCommandEncoder(descriptor: p) {
                e.setVertexBuffer(ring, offset: smallAt, index: 4)
                e.setFragmentBuffer(ring, offset: smallAt, index: 4)
                e.setRenderPipelineState(kit.smallSky)
                e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                let rays = Int(all.light[13].x)
                if rays > 0 {
                    e.setRenderPipelineState(kit.smallBeam)
                    e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 98, instanceCount: rays)
                }
                e.endEncoding()
            }
        }

        let p = MTLRenderPassDescriptor()
        (p.colorAttachments[0].texture, p.colorAttachments[0].resolveTexture) = (color, resolve)
        (p.colorAttachments[0].loadAction, p.colorAttachments[0].storeAction, p.colorAttachments[0].clearColor) = (.clear, .multisampleResolve, MTLClearColorMake(0, 0, 0, 0))
        (p.depthAttachment.texture, p.stencilAttachment.texture) = (depth, depth)
        (p.depthAttachment.loadAction, p.depthAttachment.storeAction, p.depthAttachment.clearDepth) = (.clear, .dontCare, 1)
        (p.stencilAttachment.loadAction, p.stencilAttachment.storeAction, p.stencilAttachment.clearStencil) = (.clear, .dontCare, 0)
        if let e = b.makeRenderCommandEncoder(descriptor: p) {
            e.setCullMode(.back)
            e.setFrontFacing(.counterClockwise)
            e.setVertexBuffer(cube.corners, offset: 0, index: 0)
            for (at, index) in [(boxesAt, 1), (sceneAt, 2), (lightAt, 4)] {
                e.setVertexBuffer(ring, offset: at, index: index)
                e.setFragmentBuffer(ring, offset: at, index: index)
            }
            e.setFragmentTexture(shade, index: 0)
            e.setFragmentTexture(digits.texture, index: 1)
            if isHalf {
                e.setFragmentTexture(soft, index: 3)
                e.setRenderPipelineState(kit.spread)
                e.setDepthStencilState(kit.behind)
                e.setStencilReferenceValue(0)
                e.setCullMode(.none)
                e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                e.setCullMode(.back)
            }
            e.setRenderPipelineState(kit.solid)
            e.setDepthStencilState(kit.stand)
            for part in all.parts {
                e.setStencilReferenceValue(part.mark)
                box(e, part.first, part.count)
            }
            if !all.lamps.isEmpty {
                e.setRenderPipelineState(kit.light)
                e.setDepthStencilState(kit.shine)
                e.setStencilReferenceValue(OrbitKit.lamp)
                e.setVertexBufferOffset(lampsAt, index: 1)
                e.setFragmentBufferOffset(lampsAt, index: 1)
                box(e, 0, all.lamps.count)
            }
            if parts.contains(.light), s.star > 0.01 || !s.cubes.isEmpty { shine(e, all, isBehindDone: isHalf) }
            e.endEncoding()
        }

        func pass(_ to: MTLTexture, _ pipe: MTLRenderPipelineState, _ from: MTLTexture, _ load: MTLLoadAction = .dontCare, share: Float = 1) {
            let p = MTLRenderPassDescriptor()
            p.colorAttachments[0].texture = to
            (p.colorAttachments[0].loadAction, p.colorAttachments[0].storeAction) = (load, .store)
            guard let e = b.makeRenderCommandEncoder(descriptor: p) else { return }
            e.setRenderPipelineState(pipe)
            e.setBlendColor(red: share, green: share, blue: share, alpha: share)
            e.setFragmentBuffer(ring, offset: sceneAt, index: 2)
            e.setFragmentTexture(from, index: 0)
            e.setFragmentTexture(glow[0], index: 1)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            e.endEncoding()
        }
        if parts.contains(.glow) {
            pass(glow[0], cube.bright, resolve)
            for i in 1..<glow.count { pass(glow[i], cube.small, glow[i - 1]) }
            for (i, share) in zip((1..<glow.count).reversed(), [0.7, 0.5, 0.5, 1] as [Float]) { pass(glow[i - 1], kit.wide, glow[i], .load, share: share) }
        }
        pass(target, kit.last, resolve)
        if let drawable, !isResizing { b.present(drawable) }
        b.commit()
        if let drawable, isResizing { b.waitUntilScheduled(); drawable.present() }
        if waits { b.waitUntilCompleted(); spent = b.gpuEndTime - b.gpuStartTime }
    }

    /// First behind all cubes. Then once more over each of them, but only its own: that of another would lie on it like glass.
    private func shine(_ e: MTLRenderCommandEncoder, _ all: Things, isBehindDone: Bool) {
        let count = all.light[13], rays = Int(count.x), trails = Int(count.y), isLit = all.light[5].y > 0.01
        func strip(_ pipe: MTLRenderPipelineState, _ corners: Int, _ from: Int, _ count: Int) {
            guard count > 0 else { return }
            e.setRenderPipelineState(pipe)
            e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: corners, instanceCount: count, baseInstance: from)
        }
        e.setCullMode(.none)
        e.setDepthStencilState(kit.behind)
        e.setStencilReferenceValue(0)
        if isLit, !isBehindDone {
            e.setRenderPipelineState(kit.sky)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            strip(kit.beam, 98, 0, rays)
        }
        strip(kit.trail, 482, 0, trails)
        e.setDepthStencilState(kit.over)
        for part in all.parts {
            e.setStencilReferenceValue(part.mark)
            if part.mark == 1 {
                if isLit {
                    e.setRenderPipelineState(kit.veil)
                    e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 48 * 16 * 6)
                    strip(kit.beamOver, 98, 0, rays)
                }
                strip(kit.trail, 482, 0, trails)
            } else {
                if isLit, let ray = part.ray { strip(kit.beam, 98, ray, 1) }
                if let trail = part.trail { strip(kit.trail, 482, trail, 1) }
            }
        }
    }

    /// The shadows of the whole system.
    private static func sunView(_ room: CubeScene) -> float4x4 {
        let to = SIMD3(room.sun.x, room.sun.y, room.sun.z), x = simd_normalize(simd_cross([0, 1, 0], to)), y = simd_cross(to, x), s: Float = 1 / 4.6
        return float4x4(rows: [SIMD4(x * s, 0), SIMD4(y * s, 0), SIMD4(-to / 7, 0.5), [0, 0, 0, 1]])
    }
}
