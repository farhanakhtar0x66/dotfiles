import Foundation
import simd

/// Turns a baked texture into Bayer-dithered dots.
///
/// Dots are on or off, except for a narrow band around the threshold where they fade. In a still that
/// is nearly invisible; in motion it lets terrain glide across the fixed grid instead of stepping.
/// Light, sphere and dither grid never move, so everything except the texel under each pixel is
/// solved once here. A frame is then a blend of two neighbouring texels and one compare per disc pixel.
final class Globe {
    /// Eight disc pixels, laid out for SIMD. Spare lanes in the last block repeat its first pixel.
    private struct Block {
        var dst = SIMD8<Int32>(), row = SIMD8<Int16>(), lon = SIMD8<Int16>()
        var base = SIMD8<Int16>(), kx = SIMD8<Int16>(), ky = SIMD8<Int16>(), threshold = SIMD8<Int16>()
    }

    let width: Int, height: Int
    let steps: Int
    private let tex: Texture
    private let blocks: UnsafeMutablePointer<Block>
    private var blockCount = 0
    private static let soft = 24                                                 // fade width, of 256 levels
    private var ringPixels: [UInt32] = []

    static let light = simd_normalize(V3(-0.76, 0.16, 0.62))
    private static let ambient: Float = 0.085
    static let bayer: [Int] = (0..<64).map { i in
        let x = i % 8, y = i / 8
        return (0..<3).reduce(0) { v, b in
            let xb = (x >> b) & 1, yb = (y >> b) & 1
            return v | ((xb ^ yb) << (5 - 2 * b)) | (yb << (4 - 2 * b))
        }
    }

    /// `unit` is the radius, in pixels, that a normal round world gets.
    init(world: World, texture: Texture, unit: Float) {
        tex = texture; steps = texture.w
        let R = unit * world.scale, ringOuter: Float = 2.27
        let roll = world.roll * .pi / 180, pitch = world.pitch * .pi / 180
        let axis = V3(-sin(roll) * cos(pitch), cos(roll) * cos(pitch), sin(pitch))
        let halfW = world.ringed ? R * ringOuter : R
        let halfH = world.ringed ? max(R, R * ringOuter * (abs(sin(roll)) + abs(sin(pitch)))) : R * world.squash
        width = (Int(halfW * 2) + 4 + 15) / 16 * 16
        height = (Int(halfH * 2) + 4 + 7) / 8 * 8
        blocks = .allocate(capacity: Int(4.2 * R * R) / 8 + 8)
        var block = Block(), lane = 0

        // Body frame: columns are the body's x, y (north) and z axes as seen on screen.
        let north = axis, bx = simd_normalize(simd_cross(north, V3(0, 0, 1))), bz = simd_cross(bx, north)
        let L = Globe.light
        for y in 0..<height {
            for x in 0..<width {
                let sx = (Float(x) + 0.5 - Float(width) / 2) / R, sy = (Float(height) / 2 - Float(y) - 0.5) / R
                let threshold = Float(Globe.bayer[(y & 7) * 8 + (x & 7)]) + 0.5
                let ny = sy / world.squash, rr = sx * sx + ny * ny
                let dst = UInt32(y * width + x)
                if world.ringed {
                    let P = V3(sx, sy, -(sx * axis.x + sy * axis.y) / axis.z), r = simd_length(P)
                    if r > 1.24 && r < ringOuter && (P.z > 0 || rr >= 1) {
                        let along = simd_dot(P, L)
                        let shadowed = along < 0 && simd_length(P - along * L) < 0.97
                        let lum = shadowed ? 0.03 : Globe.ringBrightness(r)
                        if lum * 64 > threshold { ringPixels.append(dst) }
                        // Opaque ring hides the globe; the faint C ring and gaps let it through.
                        if lum > 0.3 || rr >= 1 { continue }
                    }
                }
                guard rr < 1 else { continue }
                let n = V3(sx, ny, (1 - rr).squareRoot())
                let b = V3(simd_dot(n, bx), simd_dot(n, north), simd_dot(n, bz))
                let lat = asin(min(max(b.y, -1), 1)), lon = atan2(b.x, b.z)
                let east = bx * cos(lon) - bz * sin(lon)
                let up = north * cos(lat) - (bx * sin(lon) + bz * cos(lon)) * sin(lat)
                let row = min(max(Int((0.5 - lat / .pi) * Float(tex.h)), 0), tex.h - 1)
                let col = (Int(lon / (2 * .pi) * Float(steps)) + steps) % steps
                // Slightly flattened falloff: bright lit side, quick drop at the terminator.
                let d = simd_dot(n, L), lit = d > 0 ? min(pow(d, 0.5) * 1.12, 1.06) : d * 2.2
                for i in lane..<(lane == 0 ? 8 : lane + 1) {
                    block.dst[i] = Int32(dst); block.row[i] = Int16(row); block.lon[i] = Int16(col)
                    block.base[i] = Int16(lit * 256)
                    block.kx[i] = Int16(-simd_dot(east, L) * 256); block.ky[i] = Int16(-simd_dot(up, L) * 256)
                    block.threshold[i] = Int16((threshold / 64 - Globe.ambient) * 256)
                }
                lane += 1
                if lane == 8 { blocks[blockCount] = block; blockCount += 1; lane = 0 }
            }
        }
        if lane > 0 { blocks[blockCount] = block; blockCount += 1 }
    }
    deinit { blocks.deallocate() }

    private static func ringBrightness(_ r: Float) -> Float {
        let grain = 0.10 * sin(r * 61) + 0.07 * sin(r * 143)
        switch r {
        case ..<1.53: return 0.16 + grain * 0.5
        case ..<1.95: return 0.74 + grain
        case ..<2.03: return 0.03
        case 2.205..<2.225: return 0.1
        default: return 0.50 + grain * 0.6
        }
    }

    /// Clears the buffer and draws the parts that never change.
    func prepare(_ out: UnsafeMutablePointer<UInt32>, ink: UInt32, paper: UInt32) {
        out.update(repeating: paper, count: width * height)
        for i in ringPixels { out[Int(i)] = ink }
    }

    /// `center` is the texture column facing the viewer, in 1/256 texel; the fraction blends neighbouring
    /// columns so slow rotation still changes a few dots every frame. `fade` runs 0...256.
    func render(_ out: UnsafeMutablePointer<UInt32>, center: Int, fade: Int32 = 256, ink: UInt32, paper: UInt32) {
        typealias I = SIMD8<Int32>
        @inline(__always) func wide(_ v: SIMD8<Int16>) -> I { I(truncatingIfNeeded: v) }
        let texels = UnsafeRawPointer(tex.px).assumingMemoryBound(to: Int32.self)
        let mask = I(repeating: Int32(steps - 1)), w = Int32(steps), whole = Int32(center >> 8)
        let f = Int32(center & 255), g = 256 - f
        let soft = Int32(Globe.soft), softs = I(repeating: soft)
        // Index 0 is paper, `soft` is full ink.
        var ramp = (0...Globe.soft).map { shade(ink, Float($0) / Float(Globe.soft)) }
        ramp[0] = paper
        let dark = (Int32(Globe.ambient * 256) * (256 - fade)) >> 8
        ramp.withUnsafeBufferPointer { ramp in
            for n in 0..<blockCount {
                let p = blocks[n]
                let row = wide(p.row) &* w, col = wide(p.lon) &+ whole
                let ia = row &+ (col & mask), ib = row &+ ((col &+ 1) & mask)
                var a = I(), b = I()
                for i in 0..<8 { a[i] = texels[Int(ia[i])]; b[i] = texels[Int(ib[i])] }
                // Unpack albedo (unsigned) and the two slopes (signed) while blending neighbours.
                let tone = (a & 255) &* g &+ (b & 255) &* f
                let dx = ((a &<< 16) &>> 24) &* g &+ ((b &<< 16) &>> 24) &* f
                let dy = ((a &<< 8) &>> 24) &* g &+ ((b &<< 8) &>> 24) &* f
                let slope = (wide(p.kx) &* dx &+ wide(p.ky) &* dy) &>> 14
                let light = (wide(p.base) &+ slope).clamped(lowerBound: I(), upperBound: I(repeating: 400))
                let lum = (((tone &* light) &>> 16) &* fade) &>> 8
                let over = (lum &- dark &- wide(p.threshold) &+ soft / 2).clamped(lowerBound: I(), upperBound: softs)
                for i in 0..<8 { out[Int(p.dst[i])] = ramp[Int(over[i])] }
            }
        }
    }
}
