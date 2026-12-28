import Foundation
import simd

typealias V3 = SIMD3<Float>

/// Seeded 3D gradient noise. Sampling on the sphere keeps maps seamless.
final class Noise {
    private let perm: UnsafeMutablePointer<Int32>
    init(seed: UInt64) {
        perm = .allocate(capacity: 512)
        var rng = RNG(seed), t = (0..<256).map { Int32($0) }
        for i in stride(from: 255, to: 0, by: -1) { t.swapAt(i, Int(rng.next() % UInt64(i + 1))) }
        for i in 0..<512 { perm[i] = t[i & 255] }
    }
    deinit { perm.deallocate() }

    @inline(__always) private func grad(_ h: Int32, _ x: Float, _ y: Float, _ z: Float) -> Float {
        let g = h & 15
        let u = g < 8 ? x : y
        let v = g < 4 ? y : (g == 12 || g == 14 ? x : z)
        return (g & 1 == 0 ? u : -u) + (g & 2 == 0 ? v : -v)
    }

    @inline(__always) func at(_ p: V3) -> Float {
        let f = p.rounded(.down), r = p - f
        let X = Int(f.x) & 255, Y = Int(f.y) & 255, Z = Int(f.z) & 255
        let u = r * r * r * (r * (r * 6 - 15) + 10)
        let A = Int(perm[X]) + Y, B = Int(perm[X + 1]) + Y
        let AA = Int(perm[A & 255]) + Z, AB = Int(perm[(A + 1) & 255]) + Z
        let BA = Int(perm[B & 255]) + Z, BB = Int(perm[(B + 1) & 255]) + Z
        func l(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
        let (x, y, z) = (r.x, r.y, r.z)
        return l(l(l(grad(perm[AA], x, y, z), grad(perm[BA], x - 1, y, z), u.x),
                   l(grad(perm[AB], x, y - 1, z), grad(perm[BB], x - 1, y - 1, z), u.x), u.y),
                 l(l(grad(perm[AA + 1], x, y, z - 1), grad(perm[BA + 1], x - 1, y, z - 1), u.x),
                   l(grad(perm[AB + 1], x, y - 1, z - 1), grad(perm[BB + 1], x - 1, y - 1, z - 1), u.x), u.y), u.z)
    }

    func fbm(_ p: V3, _ freq: Float, _ oct: Int) -> Float {
        var s: Float = 0, a: Float = 1, q = p * freq + 17.3
        for _ in 0..<oct { s += a * at(q); a *= 0.5; q = q * 2.03 + 5.1 }
        return s
    }
    /// Sharp-crested noise in 0...1.
    func ridge(_ p: V3, _ freq: Float, _ oct: Int) -> Float {
        var s: Float = 0, a: Float = 0.5, q = p * freq + 41.7
        for _ in 0..<oct { let n = 1 - abs(at(q)) * 1.6; s += a * n * n; a *= 0.5; q = q * 2.03 + 9.2 }
        return s
    }
}

struct RNG {
    private var s: UInt64
    init(_ seed: UInt64) { s = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Float { Float(next() >> 40) / Float(1 << 24) }
    mutating func dir() -> V3 {
        let z = unit() * 2 - 1, a = unit() * 2 * .pi, r = (1 - z * z).squareRoot()
        return V3(r * sin(a), z, r * cos(a))
    }
}

@inline(__always) func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
    let t = min(max((x - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)
}
@inline(__always) func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func dir(_ lat: Float, _ lon: Float) -> V3 {
    let la = lat * .pi / 180, lo = lon * .pi / 180
    return V3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))
}
@inline(__always) func angle(_ a: V3, _ b: V3) -> Float { acos(min(max(simd_dot(a, b), -1), 1)) }

/// What the renderer samples: 4 bytes per texel (albedo, east slope, north slope, unused).
final class Texture {
    let w: Int, h: Int
    let px: UnsafeMutablePointer<SIMD4<Int8>>
    init(w: Int, h: Int) { self.w = w; self.h = h; px = .allocate(capacity: w * h) }
    deinit { px.deallocate() }
}

/// Scratch height + albedo map that world recipes paint on. Freed once baked.
final class Terrain {
    let w: Int, h: Int
    let noise: Noise
    var rng: RNG
    let height: UnsafeMutablePointer<Float>
    let albedo: UnsafeMutablePointer<Float>

    init(width: Int, seed: UInt64) {
        w = width; h = width / 2
        noise = Noise(seed: seed); rng = RNG(seed &+ 99)
        height = .allocate(capacity: w * h); albedo = .allocate(capacity: w * h)
        height.initialize(repeating: 0, count: w * h); albedo.initialize(repeating: 0.5, count: w * h)
    }
    deinit { height.deallocate(); albedo.deallocate() }

    /// Runs `f(point, height, albedo)` for every texel, across cores.
    func paint(_ f: @escaping (V3, inout Float, inout Float) -> Void) {
        DispatchQueue.concurrentPerform(iterations: h) { y in
            let lat = (0.5 - (Float(y) + 0.5) / Float(h)) * .pi, c = cos(lat), s = sin(lat)
            for x in 0..<w {
                let lon = (Float(x) + 0.5) / Float(w) * 2 * .pi
                f(V3(c * sin(lon), s, c * cos(lon)), &height[y * w + x], &albedo[y * w + x])
            }
        }
    }

    /// Visits texels within `r` radians of `c`; `t` is the distance from centre in units of `r`.
    private func stamp(_ c: V3, _ r: Float, _ reach: Float, _ f: (Int, Float) -> Void) {
        let lat = asin(min(max(c.y, -1), 1)), lon = atan2(c.x, c.z), R = r * reach
        let y0 = max(0, Int((0.5 - (lat + R) / .pi) * Float(h))), y1 = min(h - 1, Int((0.5 - (lat - R) / .pi) * Float(h)))
        guard y0 <= y1 else { return }
        for y in y0...y1 {
            let la = (0.5 - (Float(y) + 0.5) / Float(h)) * .pi, cl = cos(la), sl = sin(la)
            let den = cl * cos(lat), num = cos(R) - sl * sin(lat)
            let half: Float = den < 1e-4 || num / den <= -1 ? .pi : (num / den >= 1 ? 0 : acos(num / den))
            let cx = Int(lon / (2 * .pi) * Float(w)), n = min(w / 2, Int(half / (2 * .pi) * Float(w)) + 1)
            for k in -n..<n {
                let x = ((cx + k) % w + w) % w, lo = (Float(x) + 0.5) / Float(w) * 2 * .pi
                let t = angle(V3(cl * sin(lo), sl, cl * cos(lo)), c) / r
                if t < reach { f(y * w + x, t) }
            }
        }
    }

    func crater(_ c: V3, r: Float, depth: Float = 0.15, floor: Float = 0, rim: Float = 0, peak: Bool = false) {
        let D = depth * r
        stamp(c, r, 1.9) { i, t in
            height[i] += t < 1 ? D * (max(t * t * 1.35, 0.25) - 1) : 0.35 * D * exp(-(t - 1) * 5)
            if peak { height[i] += D * 1.1 * exp(-t * t * 40) }
            if floor != 0 && t < 1 { albedo[i] += floor * (1 - t * t) }
            if rim != 0 { albedo[i] += rim * exp(-abs(t - 1) * 5) }
        }
    }

    /// Random craters with a natural size distribution (many small, few large).
    func craters(_ n: Int, _ rMin: Float, _ rMax: Float, depth: Float = 0.15, floor: Float = 0, rim: Float = 0,
                 where keep: ((V3) -> Float)? = nil) {
        for _ in 0..<n {
            let c = rng.dir(), u = rng.unit(), v = rng.unit(), r = min(rMin / max(u, 1e-4).squareRoot(), rMax)
            if r * Float(w) / (2 * .pi) < 1.2 { continue }
            if let keep, v > keep(c) { continue }
            crater(c, r: r, depth: depth * (0.6 + 0.6 * v), floor: floor, rim: rim)
        }
    }

    /// Bright ejecta streaks around a young crater.
    func rays(_ c: V3, r: Float, reach: Float, amount: Float) {
        let e = simd_normalize(simd_cross(abs(c.y) > 0.9 ? V3(1, 0, 0) : V3(0, 1, 0), c)), n = simd_cross(c, e)
        let phase = rng.unit() * 50
        paint { [noise] p, _, a in
            let d = angle(p, c)
            guard d < reach else { return }
            let az = atan2(simd_dot(p, e), simd_dot(p, n))
            let streak = max(0, noise.at(V3(cos(az) * 3.2 + phase, sin(az) * 3.2, d * 0.8)) * 2.4 + 0.1)
            a += amount * (streak * pow(1 - d / reach, 1.4) + smooth(r * 2.4, r * 0.8, d))
        }
    }

    /// Soft-edged patch with a ragged outline; 1 inside, 0 outside.
    func blob(_ p: V3, _ c: V3, _ r: Float, rough: Float = 0.3) -> Float {
        let d = angle(p, c) / r
        return d > 2 ? 0 : smooth(1.12, 0.88, d + noise.fbm(p, 5, 4) * rough)
    }

    func bake(relief: Float) -> Texture {
        let t = Texture(w: w, h: h), step = 2 * Float.pi / Float(w)
        func q(_ v: Float) -> Int8 { Int8(min(max(v * relief * 64, -127), 127)) }
        for y in 0..<h {
            let c = max(cos((0.5 - (Float(y) + 0.5) / Float(h)) * .pi), 0.08)
            let up = max(y - 1, 0) * w, dn = min(y + 1, h - 1) * w
            for x in 0..<w {
                let dx = (height[y * w + (x + 1) % w] - height[y * w + (x + w - 1) % w]) / (2 * step * c)
                let dy = (height[up + x] - height[dn + x]) / (2 * step)
                let a = UInt8(min(max(albedo[y * w + x], 0.02), 1) * 255)
                t.px[y * w + x] = SIMD4(Int8(bitPattern: a), q(dx), q(dy), 0)
            }
        }
        return t
    }
}
