import CubeamCore
import Foundation
import simd

/// A cube of the disk map as it stands at this moment.
struct OrbitCube {
    /// In the room, and in the plane of the orbits.
    var at = SIMD3<Float>(), flat = SIMD2<Float>(), angle: Float = 0, radius: Float = 0
    var edge: Float
    /// Nothing more to see in it: it is of one piece. Or it holds the small ones together.
    var isShut = false, holdsMany = false
    /// How far the light in its seam has come up: none while the disk is still read and nobody can enter it.
    var wake: Float = 1
    /// What no folder is named for is a little darker.
    var isRest = false
    /// 1 for the one in the middle.
    var blue: Float = 0
    /// Under the pointer, and how far its lid is lifted, in parts of its edge.
    var heat: Float = 0, open: Float = 0
    /// What is written in its lid, and how much of it is there.
    var number = "", ink: Float = 1
    /// How strong the ray of the middle is that goes to it, how strong its own trail, and where that is stopped.
    var ray: Float = 0.4, trail: Float = 1, stop = SIMD4<Float>(9, 0, 9, 0)

    /// How round the edges of one of this size are.
    nonisolated static func round(_ edge: Float) -> Float { min(0.034, edge * 0.06) }
}

/// All of the map at this moment.
struct OrbitScene {
    var core: OrbitCube, cubes: [OrbitCube] = []
    /// How strong the light of the middle is.
    var star: Float = 1
    /// A ring of light that runs out: how far and how strong.
    var wave = SIMD2<Float>()
    var plane = Orbits.Plane()
    /// The names, in points of the window: under them the light is weaker.
    var names: [CGRect] = []
}

/// From where the map is seen. The middle of it stands at a point of the window, and so many points make one unit.
struct OrbitEye: Equatable {
    let size: CGSize, unit: Float, middle: CGPoint
    /// World to clip.
    let view: float4x4
    let eye: SIMD3<Float>, near: Float, far: Float
    private static let lens: Float = 5 * .pi / 180

    init(size: CGSize, unit: Double, middle: CGPoint) {
        (self.size, self.unit, self.middle) = (size, Float(unit), middle)
        let w = Float(size.width), h = Float(size.height), away = h / self.unit / 2 / tan(Self.lens), k = 1 / tan(Self.lens), x = DaysBody.right, y = DaysBody.up, z = DaysBody.sight
        eye = z * away
        (near, far) = (max(1, away - 7), away + 7)
        let look = float4x4(rows: [SIMD4(x, -simd_dot(x, eye)), SIMD4(y, -simd_dot(y, eye)), SIMD4(z, -simd_dot(z, eye)), [0, 0, 0, 1]])
        let lens = float4x4(rows: [[k * h / w, 0, 1 - 2 * Float(middle.x) / w, 0], [0, k, 2 * Float(middle.y) / h - 1, 0], [0, 0, far / (near - far), far * near / (near - far)], [0, 0, -1, 0]])
        view = lens * look
    }
    var away: Float { simd_length(eye) }
    func point(of p: SIMD3<Float>) -> CGPoint {
        let c = view * SIMD4(p, 1)
        return CGPoint(x: Double(c.x / c.w * 0.5 + 0.5) * size.width, y: Double(0.5 - c.y / c.w * 0.5) * size.height)
    }
    /// Where something on an orbit stands in the room.
    func place(_ angle: Double, _ radius: Double, _ plane: Orbits.Plane) -> SIMD3<Float> {
        let p = SIMD3<Float>(plane.seen(angle, radius)), k = (away - p.z) / away
        return DaysBody.right * (p.x * k) + DaysBody.up * (p.y * k) + DaysBody.sight * p.z
    }
    /// How a cube there is turned: all show the reader the same side, or the number of one at the edge would lean.
    func turn(at p: SIMD3<Float>) -> simd_quatf {
        let lids = simd_quatf(angle: Float(Orbits.tilt), axis: DaysBody.right), x = simd_cross(DaysBody.sight, simd_normalize(eye - p)), l = simd_length(x)
        return l < 1e-6 ? lids : simd_quatf(angle: asin(min(1, l)), axis: x / l) * lids
    }
}
