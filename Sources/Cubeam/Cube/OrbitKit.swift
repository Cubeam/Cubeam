import CubeamCore
import Foundation
import Metal

/// What it takes to draw the disk map: made when the map is first opened, elsewhere than on the main thread, because macOS translates its shaders then.
struct OrbitKit: @unchecked Sendable {
    let cube: CubeKit
    let solid, light, sky, veil, beam, beamOver, trail, wide, last: MTLRenderPipelineState
    /// The same light at half the size, and how it is laid behind the cubes.
    let smallSky, smallBeam, spread: MTLRenderPipelineState
    /// A cube leaves its number behind, what shines in its seam one bit more. The light behind them goes where nothing stands, and a cube is lit by its own light only.
    let stand, shine, behind, over: MTLDepthStencilState
    static let depth = MTLPixelFormat.depth32Float_stencil8, lamp: UInt32 = 0x80

    init?(_ cube: CubeKit) {
        self.cube = cube
        do {
            let library = try cube.device.makeLibrary(source: cubeShaderSource + orbitShaderSource, options: nil)
            func pipe(_ vertex: String, _ fragment: String, over: Bool = false, isSmall: Bool = false) throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: vertex)
                d.fragmentFunction = library.makeFunction(name: fragment)
                d.rasterSampleCount = isSmall ? 1 : CubeKit.samples
                if !isSmall { (d.depthAttachmentPixelFormat, d.stencilAttachmentPixelFormat) = (Self.depth, Self.depth) }
                guard let c = d.colorAttachments[0] else { throw CocoaError(.featureUnsupported) }
                c.pixelFormat = CubeKit.solidFormat
                if over {
                    c.isBlendingEnabled = true
                    (c.sourceRGBBlendFactor, c.sourceAlphaBlendFactor) = (.one, .one)
                    (c.destinationRGBBlendFactor, c.destinationAlphaBlendFactor) = (.oneMinusSourceAlpha, .oneMinusSourceAlpha)
                }
                return try cube.device.makeRenderPipelineState(descriptor: d)
            }
            solid = try pipe("lumpVertex", "lumpFragment")
            light = try pipe("lampVertex", "lampFragment")
            sky = try pipe("skyLightVertex", "skyLightFragment", over: true)
            veil = try pipe("veilVertex", "veilFragment", over: true)
            beam = try pipe("beamVertex", "beamFragment", over: true)
            beamOver = try pipe("beamVertex", "beamOverFragment", over: true)
            trail = try pipe("trailVertex", "trailFragment", over: true)
            smallSky = try pipe("skyLightVertex", "skyLightFragment", over: true, isSmall: true)
            smallBeam = try pipe("beamVertex", "beamFragment", over: true, isSmall: true)
            spread = try pipe("pageVertex", "spreadFragment")
            func page(_ fragment: String, _ format: MTLPixelFormat, adds: Bool = false) throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: "pageVertex")
                d.fragmentFunction = library.makeFunction(name: fragment)
                guard let c = d.colorAttachments[0] else { throw CocoaError(.featureUnsupported) }
                (c.pixelFormat, c.isBlendingEnabled) = (format, adds)
                (c.sourceRGBBlendFactor, c.sourceAlphaBlendFactor) = (.blendColor, .blendColor)
                (c.destinationRGBBlendFactor, c.destinationAlphaBlendFactor) = (.one, .one)
                return try cube.device.makeRenderPipelineState(descriptor: d)
            }
            wide = try page("largeFragment", CubeKit.hdr, adds: true)
            last = try page("orbitLastFragment", CubeKit.screen)
        } catch {
            Journal.problem(.drawing, error)
            return nil
        }
        func state(_ depth: MTLCompareFunction, writes: Bool, _ stencil: MTLCompareFunction, _ then: MTLStencilOperation = .keep, read: UInt32 = 0xFF, write: UInt32 = 0xFF) -> MTLDepthStencilState? {
            let d = MTLDepthStencilDescriptor(), s = MTLStencilDescriptor()
            (d.depthCompareFunction, d.isDepthWriteEnabled) = (depth, writes)
            (s.stencilCompareFunction, s.depthStencilPassOperation, s.readMask, s.writeMask) = (stencil, then, read, write)
            (d.frontFaceStencil, d.backFaceStencil) = (s, s)
            return cube.device.makeDepthStencilState(descriptor: d)
        }
        guard let stand = state(.less, writes: true, .always, .replace), let shine = state(.less, writes: true, .always, .replace, write: Self.lamp),
              let behind = state(.always, writes: false, .equal), let over = state(.less, writes: false, .equal, read: ~Self.lamp & 0xFF) else { return nil }
        (self.stand, self.shine, self.behind, self.over) = (stand, shine, behind, over)
    }
}
