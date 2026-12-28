import Foundation
import simd

struct World {
    let id: String, group: String
    /// Three caption lines, in the reference's telegraphic style.
    let lines: [String]
    var scale: Float = 1, squash: Float = 1
    var roll: Float = 0, pitch: Float = 0
    var ringed = false, retrograde = false
    /// Longitude facing the viewer at start.
    var start: Float = 0
    var relief: Float = 1
    let paint: (Terrain) -> Void

    var name: String { String(lines[0].prefix { $0 != " " }) }

    func texture(width: Int) -> Texture {
        let seed = id.utf8.reduce(UInt64(7)) { $0 &* 131 &+ UInt64($1) }
        let t = Terrain(width: width, seed: seed)
        paint(t)
        return t.bake(relief: relief)
    }
    static func find(_ id: String) -> World? { all.first { $0.id == id } }
}

// MARK: - Shared surface recipes

/// Rolling cratered ground: the base for most airless bodies.
private func rock(_ t: Terrain, tone: Float, vary: Float = 0.12, bumps: Float = 0.022, craters n: Int = 1500,
                  max rMax: Float = 0.2, depth: Float = 0.16, floor: Float = -0.05, rim: Float = 0.05,
                  where keep: ((V3) -> Float)? = nil) {
    let N = t.noise
    t.paint { p, h, a in
        h = bumps * 1.7 * N.fbm(p, 3, 4)
        a = tone + vary * N.fbm(p + 9, 2.2, 5)
    }
    t.craters(n / 2, 0.022, rMax, depth: depth * 1.7, floor: floor, rim: rim, where: keep)
}

/// Long thin great-circle cracks. Positive `tone` brightens, positive `cut` digs.
private func cracks(_ t: Terrain, _ n: Int, width: Float, tone: Float, cut: Float, wobble: Float = 0.08,
                    near c: V3? = nil, within: Float = 0.6) {
    let N = t.noise
    let lines = (0..<n).map { _ in (t.rng.dir(), t.rng.unit() * 40, t.rng.dir(), 0.5 + t.rng.unit()) }
    t.paint { p, h, a in
        if let c, angle(p, c) > within { return }
        let w1 = N.fbm(p, 2.5, 3) * wobble
        for (pole, off, mid, k) in lines {
            let w = width * k
            let d = abs(simd_dot(p, pole) + w1 + 0.03 * N.at(p * 3 + off))
            guard d < w * 2, c != nil || simd_dot(p, mid) > -0.2 else { continue }
            let s = smooth(w * 2, w * 0.4, d)
            a += tone * s; h -= cut * s
        }
    }
}

/// Banded atmosphere. `bands` are (latitude, brightness) stops, interpolated.
private func gas(_ t: Terrain, _ bands: [(Float, Float)], swirl: Float, storm: (Float, Float, Float, Float)? = nil) {
    let N = t.noise
    t.paint { p, _, a in
        let q = V3(p.x, p.y * 3.5, p.z)
        let turb = N.fbm(q + 0.35 * N.fbm(q, 3, 3), 4, 5)
        var lat = asin(min(max(p.y, -1), 1)) * 180 / .pi + turb * swirl
        var spot: Float = 0
        if let (sLat, sLon, r, _) = storm {
            var d = p - dir(sLat, sLon); d.y *= 1.9
            let k = simd_length(d) / r
            spot = smooth(1.05, 0.8, k)
            lat += (p.y < sin(sLat * .pi / 180) ? -1 : 1) * 9 * exp(-pow(max(k - 0.9, 0), 2) * 5) * (1 - spot)
        }
        var v = bands[0].1
        for i in 1..<bands.count where lat <= bands[i - 1].0 {
            v = mix(bands[i - 1].1, bands[i].1, smooth(bands[i - 1].0, bands[i].0, lat))
        }
        a = v + turb * 0.05
        if let storm { a = mix(a, storm.3 + 0.1 * turb, spot) }
    }
}

private typealias Patch = (lat: Float, lon: Float, r: Float)
private func cover(_ t: Terrain, _ patches: [Patch], rough: Float = 0.3) -> (V3) -> Float {
    let c = patches.map { (dir($0.lat, $0.lon), $0.r * .pi / 180) }
    return { p in
        var m: Float = 0
        for (d, r) in c where simd_dot(p, d) > cos(min(r * 2, 3.1)) { m = max(m, t.blob(p, d, r, rough: rough)) }
        return m
    }
}

// MARK: - Catalogue

extension World {
    static let groups = ["TERRA", "MARS", "JUPITER", "SATURN", "URANUS", "NEPTUNE", "PLUTO", "PLANETS"]

    static let all: [World] = [
        World(id: "luna", group: "TERRA", lines: [
            "LUNA - SELENE - TERRA I - 384400 KM FROM TERRA",
            "R 1737.4 KM - DENSITY 3.344 G/CM3 - G 1.62 M/S2",
            "ORBIT 27.32 D - TIDALLY LOCKED - 95 K TO 390 K AT EQUATOR"], relief: 1.15) { t in
            // Real mare positions, near side centred on longitude 0.
            let sea = cover(t, [(33, -16, 19), (28, 18, 11), (8, 30, 14), (17, 59, 8), (-6, 51, 11), (-15, 35, 6),
                                (18, -57, 19), (0, -45, 16), (-24, -39, 7), (-20, -17, 12), (13, 4, 5), (57, -10, 7),
                                (57, 15, 6), (4, -22, 10), (27, 147, 5), (-20, -95, 5), (-34, 163, 9)])
            rock(t, tone: 0.54, vary: 0.2, bumps: 0.034, craters: 2000, max: 0.17, depth: 0.2) { 1 - 0.85 * sea($0) }
            let N = t.noise
            t.paint { p, h, a in
                let m = sea(p)
                a = mix(a, 0.30 + 0.09 * N.fbm(p, 6, 4), m); h = h * (1 - 0.55 * m) - 0.012 * m
            }
            for (la, lo, r, reach, amt) in [(-43, -11, 0.025, 1.0, 0.42), (10, -20, 0.028, 0.36, 0.5), (8, -38, 0.012, 0.24, 0.45),
                                            (24, -47, 0.014, 0.18, 0.6), (-9, 61, 0.02, 0.25, 0.35), (36, 103, 0.02, 0.6, 0.4),
                                            (-20, -128, 0.02, 0.45, 0.35)] as [(Float, Float, Float, Float, Float)] {
                t.crater(dir(la, lo), r: r, depth: 0.22, peak: true)
                t.rays(dir(la, lo), r: r, reach: reach, amount: amt)
            }
        },
        World(id: "phobos", group: "MARS", lines: [
            "PHOBOS - FEAR - MARS I - 9376 KM FROM MARS",
            "R 11.1 KM - DENSITY 1.876 G/CM3 - G 0.0057 M/S2",
            "ORBIT 0.32 D - TIDALLY LOCKED - 233 K MEAN"], scale: 0.92, squash: 0.82, roll: 12, start: -30, relief: 1.3) { t in
            rock(t, tone: 0.42, bumps: 0.06, craters: 900, max: 0.24, depth: 0.24)
            t.crater(dir(1, -49), r: 0.42, depth: 0.24, floor: 0.12, rim: 0.1)   // Stickney
            cracks(t, 16, width: 0.007, tone: -0.05, cut: 0.006, wobble: 0.02)   // grooves
        },
        World(id: "deimos", group: "MARS", lines: [
            "DEIMOS - DREAD - MARS II - 23463 KM FROM MARS",
            "R 6.2 KM - DENSITY 1.47 G/CM3 - G 0.003 M/S2",
            "ORBIT 1.26 D - TIDALLY LOCKED - 233 K MEAN"], scale: 0.8, squash: 0.8, roll: -8) { t in
            rock(t, tone: 0.5, vary: 0.2, bumps: 0.085, craters: 220, max: 0.16, depth: 0.12)
            t.crater(dir(-60, 20), r: 0.6, depth: 0.12)
        },
        World(id: "io", group: "JUPITER", lines: [
            "IO - JUPITER I - 421700 KM FROM JUPITER",
            "R 1821.6 KM - DENSITY 3.528 G/CM3 - G 1.80 M/S2",
            "ORBIT 1.77 D - TIDALLY LOCKED - 90 K TO 130 K - LAVA 1600 K"], start: -100, relief: 0.8) { t in
            let N = t.noise
            t.paint { p, h, a in
                h = 0.012 * N.fbm(p, 4, 6) + 0.03 * smooth(0.62, 0.8, N.ridge(p, 2.4, 3))
                a = 0.6 + 0.42 * N.fbm(p, 2.4, 5) - 0.28 * smooth(0.65, 0.95, abs(p.y))
            }
            for _ in 0..<110 {                                                   // paterae
                let c = t.rng.dir(), r = 0.022 + 0.06 * pow(t.rng.unit(), 2)
                t.crater(c, r: r, depth: 0.1, floor: -0.55, rim: t.rng.unit() < 0.35 ? 0.28 : 0.03)
            }
            for (la, lo, r) in [(-19, -105, 0.3), (13, 52, 0.12), (-2, 110, 0.16)] as [(Float, Float, Float)] {
                let c = dir(la, lo)                                              // Pele's red ring, Loki, Prometheus
                t.paint { p, _, a in
                    let d = angle(p, c) / r + 0.12 * N.fbm(p, 5, 3)
                    a += -0.34 * exp(-pow((d - 1) * 5, 2)) - 0.45 * smooth(0.3, 0.18, d)
                }
            }
        },
        World(id: "europa", group: "JUPITER", lines: [
            "EUROPA - JUPITER II - 670900 KM FROM JUPITER",
            "R 1560.8 KM - DENSITY 3.013 G/CM3 - G 1.31 M/S2",
            "ORBIT 3.55 D - TIDALLY LOCKED - 50 K TO 125 K"]) { t in
            let N = t.noise
            t.paint { p, h, a in
                h = 0.004 * N.fbm(p, 9, 4)
                a = 0.80 + 0.08 * N.fbm(p, 3, 4) - 0.26 * smooth(0.05, 0.4, N.fbm(p + 3, 1.7, 5)) * smooth(0.9, 0.5, abs(p.y))
            }
            cracks(t, 34, width: 0.010, tone: -0.32, cut: 0.004, wobble: 0.16)
            cracks(t, 40, width: 0.005, tone: -0.25, cut: 0.004, wobble: 0.3)
            t.craters(25, 0.014, 0.03, depth: 0.1, rim: 0.1)
        },
        World(id: "ganymede", group: "JUPITER", lines: [
            "GANYMEDE - JUPITER III - 1070400 KM FROM JUPITER",
            "R 2634.1 KM - DENSITY 1.936 G/CM3 - G 1.43 M/S2",
            "ORBIT 7.15 D - TIDALLY LOCKED - 70 K TO 152 K"], start: 160) { t in
            rock(t, tone: 0.6, bumps: 0.016, craters: 900, max: 0.07, rim: 0.12)
            let N = t.noise, galileo = dir(35, 145)
            t.paint { p, h, a in
                // Old dark plates split by bright grooved lanes.
                let plate = smooth(-0.04, 0.06, N.fbm(p, 1.9, 5) - 0.05)
                let dark = max(plate, t.blob(p, galileo, 0.55, rough: 0.25))
                a -= 0.33 * dark
                h += (1 - dark) * 0.0035 * sin(simd_dot(p, V3(38, 60, 25)) + 9 * N.fbm(p, 1.5, 2))
                a += 0.25 * smooth(0.78, 0.95, abs(p.y) + 0.06 * N.fbm(p, 6, 3))
            }
            for _ in 0..<7 { let c = t.rng.dir(); t.crater(c, r: 0.025); t.rays(c, r: 0.025, reach: 0.3, amount: 0.4) }
        },
        World(id: "callisto", group: "JUPITER", lines: [
            "CALLISTO - JUPITER IV - 1882700 KM FROM JUPITER",
            "R 2410.3 KM - DENSITY 1.834 G/CM3 - G 1.24 M/S2",
            "ORBIT 16.69 D - TIDALLY LOCKED - 80 K TO 165 K"], start: -45) { t in
            rock(t, tone: 0.36, vary: 0.1, bumps: 0.014, craters: 3000, max: 0.06, floor: 0.12, rim: 0.2)
            let N = t.noise
            for (c, R) in [(dir(14, -56), Float(0.62)), (dir(30, 140), 0.36)] {  // Valhalla, Asgard ring systems
                t.paint { p, h, a in
                    let d = angle(p, c) / R + 0.05 * N.fbm(p, 6, 3)
                    guard d < 1.1 else { return }
                    let k = 1 - smooth(0.4, 1.1, d)
                    a += 0.42 * smooth(0.34, 0.16, d) + 0.12 * k * sin(d * 48); h += 0.004 * k * sin(d * 48)
                }
            }
        },
        World(id: "mimas", group: "SATURN", lines: [
            "MIMAS - SATURN I - 185540 KM FROM SATURN",
            "R 198.2 KM - DENSITY 1.15 G/CM3 - G 0.064 M/S2",
            "ORBIT 0.94 D - TIDALLY LOCKED - 64 K MEAN"], scale: 0.95, squash: 0.96, start: -105, relief: 1.1) { t in
            rock(t, tone: 0.62, bumps: 0.03, craters: 2200, max: 0.11, depth: 0.24)
            t.crater(dir(-1, -112), r: 0.33, depth: 0.32, rim: 0.12, peak: true) // Herschel
        },
        World(id: "enceladus", group: "SATURN", lines: [
            "ENCELADUS - SATURN II - 237948 KM FROM SATURN",
            "R 252.1 KM - DENSITY 1.609 G/CM3 - G 0.113 M/S2",
            "ORBIT 1.37 D - TIDALLY LOCKED - 33 K TO 145 K"], pitch: -28) { t in
            let N = t.noise
            t.paint { p, h, a in h = 0.03 * N.fbm(p, 4, 4); a = 0.74 + 0.1 * N.fbm(p, 3, 4) }
            t.craters(700, 0.014, 0.07, depth: 0.16) { smooth(-0.1, 0.45, $0.y + 0.3 * N.fbm($0, 1.5, 2)) }
            cracks(t, 26, width: 0.006, tone: -0.2, cut: 0.012, wobble: 0.2)
            t.paint { p, h, a in                                                 // tiger stripes
                guard p.y < -0.8 else { return }
                let s = p.x + 0.06 * N.fbm(p, 4, 3), k = smooth(-0.86, -0.92, p.y)
                let g = pow(max(0, cos(s * 34)), 6) * k
                a -= 0.5 * g; h -= 0.014 * g
            }
        },
        World(id: "tethys", group: "SATURN", lines: [
            "TETHYS - SATURN III - 294670 KM FROM SATURN",
            "R 531.1 KM - DENSITY 0.984 G/CM3 - G 0.146 M/S2",
            "ORBIT 1.89 D - TIDALLY LOCKED - 86 K MEAN"], start: -110) { t in
            rock(t, tone: 0.72, bumps: 0.022, craters: 2000, max: 0.1, depth: 0.2)
            t.crater(dir(32, -129), r: 0.42, depth: 0.12, rim: 0.08, peak: true) // Odysseus
            let pole = simd_normalize(simd_cross(dir(40, 0), dir(-50, 20))), N = t.noise
            t.paint { p, h, a in                                                 // Ithaca Chasma
                let g = smooth(0.06, 0.03, abs(simd_dot(p, pole) + 0.05 * N.fbm(p, 3, 4))) * smooth(-0.3, 0, p.z)
                h -= 0.03 * g; a -= 0.08 * g
            }
        },
        World(id: "dione", group: "SATURN", lines: [
            "DIONE - SATURN IV - 377420 KM FROM SATURN",
            "R 561.4 KM - DENSITY 1.478 G/CM3 - G 0.232 M/S2",
            "ORBIT 2.74 D - TIDALLY LOCKED - 87 K MEAN"], start: 90) { t in
            rock(t, tone: 0.6, vary: 0.18, bumps: 0.02, craters: 1600, max: 0.12)
            cracks(t, 16, width: 0.011, tone: 0.32, cut: 0.008, wobble: 0.3, near: dir(5, 90), within: 1.2) // ice cliffs
        },
        World(id: "rhea", group: "SATURN", lines: [
            "RHEA - SATURN V - 527070 KM FROM SATURN",
            "R 763.5 KM - DENSITY 1.236 G/CM3 - G 0.264 M/S2",
            "ORBIT 4.52 D - TIDALLY LOCKED - 53 K TO 99 K"]) { t in
            rock(t, tone: 0.64, vary: 0.14, bumps: 0.024, craters: 2600, max: 0.17, depth: 0.19)
            let c = dir(-14, -65); t.crater(c, r: 0.03); t.rays(c, r: 0.03, reach: 0.6, amount: 0.35)
        },
        World(id: "titan", group: "SATURN", lines: [
            "TITAN - SATURN VI - 1221870 KM FROM SATURN",
            "R 2574.7 KM - DENSITY 1.880 G/CM3 - G 1.35 M/S2",
            "ORBIT 15.95 D - TIDALLY LOCKED - 94 K - METHANE RAIN"], start: 100, relief: 0.5) { t in
            let N = t.noise
            let dunes = cover(t, [(-7, 105, 24), (-10, 60, 16), (-5, 150, 20), (-8, -155, 18), (-8, -60, 22), (-10, -15, 17), (72, 50, 13), (78, -40, 9)], rough: 0.6)
            t.paint { p, h, a in
                h = 0.008 * N.fbm(p, 3, 4)
                a = 0.58 + 0.12 * N.fbm(p, 2, 5) - 0.27 * dunes(p) + 0.1 * smooth(0.5, 1, -p.y)
            }
        },
        World(id: "hyperion", group: "SATURN", lines: [
            "HYPERION - SATURN VII - 1500930 KM FROM SATURN",
            "R 135 KM - DENSITY 0.544 G/CM3 - G 0.018 M/S2",
            "ORBIT 21.28 D - CHAOTIC ROTATION - 93 K MEAN"], scale: 0.95, squash: 0.76, roll: 24, relief: 1.5) { t in
            rock(t, tone: 0.55, bumps: 0.06, craters: 0)
            t.craters(1500, 0.04, 0.12, depth: 0.3, floor: -0.22, rim: 0.05)     // the sponge
            t.crater(dir(10, 20), r: 0.75, depth: 0.12)
        },
        World(id: "iapetus", group: "SATURN", lines: [
            "IAPETUS - SATURN VIII - 3560840 KM FROM SATURN",
            "R 734.5 KM - DENSITY 1.088 G/CM3 - G 0.223 M/S2",
            "ORBIT 79.32 D - TIDALLY LOCKED - 90 K TO 130 K"], start: -5) { t in
            rock(t, tone: 0.78, bumps: 0.024, craters: 1900, max: 0.2, depth: 0.18)
            let N = t.noise
            t.paint { p, h, a in
                // Cassini Regio: the leading side is coal dark, the rest snow bright.
                let d = -p.x - 0.75 * p.y * p.y + 0.28 * N.fbm(p, 3, 5)
                a = mix(a, 0.17 + 0.04 * N.fbm(p, 7, 3), smooth(-0.02, 0.1, d))
                h += 0.03 * exp(-pow(p.y / 0.017, 2)) * smooth(0.1, -0.3, p.x)   // equatorial ridge
            }
        },
        World(id: "miranda", group: "URANUS", lines: [
            "MIRANDA - URANUS V - 129900 KM FROM URANUS",
            "R 235.8 KM - DENSITY 1.15 G/CM3 - G 0.077 M/S2",
            "ORBIT 1.41 D - TIDALLY LOCKED - 60 K MEAN"], scale: 0.95, squash: 0.97, pitch: -40, relief: 1.2) { t in
            rock(t, tone: 0.58, bumps: 0.03, craters: 1100, max: 0.08)
            let N = t.noise
            for (la, lo, r) in [(-75, 0, 0.42), (-25, 95, 0.5), (-28, -80, 0.52), (-20, 5, 0.3)] as [(Float, Float, Float)] {
                let c = dir(la, lo)                                              // coronae: racetrack ridges
                t.paint { p, h, a in
                    let q = abs(p - c + 0.07 * V3(N.fbm(p, 3, 3), N.fbm(p + 7, 3, 3), N.fbm(p + 13, 3, 3)))
                    let d = max(max(q.x, q.y), q.z) * 0.4 + simd_length(q) * 0.65
                    let k = smooth(r * 1.04, r * 0.97, d + 0.02 * N.fbm(p, 4, 3))
                    let s = sin(d / r * 30) * (0.6 + 0.6 * N.fbm(p, 5, 3))
                    h = mix(h, 0.009 * s, k); a = mix(a, 0.46 + 0.14 * s, k)
                }
            }
        },
        World(id: "ariel", group: "URANUS", lines: [
            "ARIEL - URANUS I - 190900 KM FROM URANUS",
            "R 578.9 KM - DENSITY 1.52 G/CM3 - G 0.249 M/S2",
            "ORBIT 2.52 D - TIDALLY LOCKED - 60 K MEAN"], pitch: -20) { t in
            rock(t, tone: 0.66, bumps: 0.018, craters: 1300, max: 0.06, rim: 0.12)
            cracks(t, 9, width: 0.034, tone: 0.05, cut: 0.03, wobble: 0.16)     // chasmata
        },
        World(id: "umbriel", group: "URANUS", lines: [
            "UMBRIEL - URANUS II - 266000 KM FROM URANUS",
            "R 584.7 KM - DENSITY 1.54 G/CM3 - G 0.23 M/S2",
            "ORBIT 4.14 D - TIDALLY LOCKED - 75 K MEAN"], pitch: -20) { t in
            rock(t, tone: 0.34, vary: 0.08, bumps: 0.026, craters: 2300, max: 0.16, depth: 0.2, rim: 0.03)
            t.crater(dir(22, 25), r: 0.13, depth: 0.12, floor: 0.45, rim: 0.3)   // Wunda's bright ring
        },
        World(id: "titania", group: "URANUS", lines: [
            "TITANIA - URANUS III - 436300 KM FROM URANUS",
            "R 788.4 KM - DENSITY 1.66 G/CM3 - G 0.365 M/S2",
            "ORBIT 8.71 D - TIDALLY LOCKED - 70 K MEAN"], pitch: -15) { t in
            rock(t, tone: 0.54, bumps: 0.022, craters: 1700, max: 0.09, rim: 0.08)
            cracks(t, 4, width: 0.045, tone: 0.06, cut: 0.045, wobble: 0.15)      // Messina Chasmata
            t.crater(dir(15, 40), r: 0.2, depth: 0.16, peak: true)
        },
        World(id: "oberon", group: "URANUS", lines: [
            "OBERON - URANUS IV - 583500 KM FROM URANUS",
            "R 761.4 KM - DENSITY 1.56 G/CM3 - G 0.332 M/S2",
            "ORBIT 13.46 D - TIDALLY LOCKED - 75 K MEAN"], pitch: -15) { t in
            rock(t, tone: 0.48, bumps: 0.028, craters: 2300, max: 0.15, depth: 0.2, floor: -0.12, rim: 0.1)
            for _ in 0..<6 { let c = t.rng.dir(); t.crater(c, r: 0.05, floor: -0.2); t.rays(c, r: 0.04, reach: 0.3, amount: 0.3) }
        },
        World(id: "triton", group: "NEPTUNE", lines: [
            "TRITON - NEPTUNE I - 354759 KM FROM NEPTUNE",
            "R 1353.4 KM - DENSITY 2.061 G/CM3 - G 0.779 M/S2",
            "ORBIT 5.88 D RETROGRADE - TIDALLY LOCKED - 38 K"], pitch: -30, retrograde: true) { t in
            let N = t.noise
            t.paint { p, h, a in
                let cap = smooth(-0.02, -0.16, p.y + 0.16 * N.fbm(p, 3, 5))
                // Cantaloupe terrain north of the cap: packed dimples.
                let c = abs(N.at(p * 13)) + 0.5 * abs(N.at(p * 26))
                h = mix(0.06 * c, 0.012 * N.fbm(p, 5, 4), cap)
                a = mix(0.46 + 0.3 * c, 0.76 + 0.12 * N.fbm(p, 6, 4), cap)
            }
            cracks(t, 12, width: 0.009, tone: 0.1, cut: -0.006, wobble: 0.25)
            for _ in 0..<45 {                                                    // geyser streaks
                let c = dir(-25 - 45 * t.rng.unit(), 360 * t.rng.unit()), e = simd_normalize(simd_cross(V3(0, 1, 0), c))
                let n = simd_cross(c, e), len = 0.06 + 0.12 * t.rng.unit()
                t.paint { p, _, a in
                    guard simd_dot(p, c) > 0.97 else { return }
                    let u = simd_dot(p, e) * 0.8 + simd_dot(p, n) * 0.6, v = simd_dot(p, n) * 0.8 - simd_dot(p, e) * 0.6
                    if u > 0 && u < len { a -= 0.4 * smooth(0.012 + u * 0.12, 0, abs(v)) * (1 - u / len) }
                }
            }
        },
        World(id: "charon", group: "PLUTO", lines: [
            "CHARON - PLUTO I - 19596 KM FROM PLUTO",
            "R 606.0 KM - DENSITY 1.702 G/CM3 - G 0.288 M/S2",
            "ORBIT 6.39 D - MUTUALLY LOCKED - 53 K MEAN"], pitch: 25) { t in
            let N = t.noise
            rock(t, tone: 0.55, bumps: 0.024, craters: 1300, max: 0.09, rim: 0.08) { $0.y > -0.1 ? 1 : 0.35 }
            t.paint { p, h, a in
                a -= 0.34 * smooth(0.82, 0.93, p.y + 0.05 * N.fbm(p, 4, 4))      // Mordor Macula
                let g = smooth(0.075, 0.03, abs(p.y + 0.08 + 0.14 * N.fbm(p, 2, 4)))
                h -= 0.05 * g; a -= 0.08 * g                                     // Serenity Chasma
            }
        },
        World(id: "mercury", group: "PLANETS", lines: [
            "MERCURY - SOL I - 57.9 M KM FROM SOL",
            "R 2439.7 KM - DENSITY 5.427 G/CM3 - G 3.70 M/S2",
            "YEAR 87.97 D - 3:2 SPIN LOCK - 100 K TO 700 K"]) { t in
            rock(t, tone: 0.5, bumps: 0.02, craters: 2800, max: 0.13, depth: 0.19)
            t.crater(dir(30, 160), r: 0.31, depth: 0.05, floor: 0.12, rim: 0.05) // Caloris
            for _ in 0..<9 { let c = t.rng.dir(); t.crater(c, r: 0.02); t.rays(c, r: 0.02, reach: 0.55, amount: 0.38) }
        },
        World(id: "venus", group: "PLANETS", lines: [
            "VENUS - SOL II - 108.2 M KM FROM SOL",
            "R 6051.8 KM - DENSITY 5.243 G/CM3 - G 8.87 M/S2",
            "YEAR 224.70 D - DAY 243 D RETROGRADE - 737 K MEAN"], retrograde: true) { t in
            let N = t.noise
            t.paint { p, _, a in                                                 // sideways-Y cloud deck
                let lon = atan2(p.x, p.z)
                let q = V3(p.x, p.y * 2.6, p.z) + 0.5 * N.fbm(p, 2, 3)
                a = 0.74 + 0.16 * N.fbm(q, 2, 5) - 0.16 * smooth(0.25, 0, abs(abs(p.y) - 0.35 * abs(sin(lon / 2)))) + 0.12 * smooth(0.6, 0.95, abs(p.y))
            }
        },
        World(id: "terra", group: "PLANETS", lines: [
            "TERRA - EARTH - SOL III - 149.6 M KM FROM SOL",
            "R 6371.0 KM - DENSITY 5.513 G/CM3 - G 9.81 M/S2",
            "YEAR 365.26 D - DAY 23.93 H - 184 K TO 330 K"], roll: -23, start: 15, relief: 0.9) { t in
            let N = t.noise
            t.paint { p, h, a in
                let q = simd_normalize(p + 0.035 * V3(N.fbm(p, 6, 4), N.fbm(p + 5, 6, 4), N.fbm(p + 11, 6, 4)))
                let lat = asin(min(max(q.y, -1), 1)) * 180 / .pi, lon = atan2(q.x, q.z) * 180 / .pi
                let land = Coast.isLand(lat: lat, lon: lon)
                h = land ? 0.02 * N.ridge(p, 5, 5) : 0
                let desert = smooth(14, 22, abs(lat)) * smooth(36, 28, abs(lat))
                a = land ? 0.44 + 0.2 * desert + 0.1 * N.fbm(p, 5, 4) : 0.13
                if lat > 78 || lat < -68 || (land && lat > 66 && lon < -20 && lon > -58) { a = 0.92 }
                let c = N.fbm(V3(p.x, p.y * 1.7, p.z) + 0.45 * N.fbm(p, 2.2, 4), 2.6, 6)
                let cloud = smooth(0.12, 0.5, c + 0.1 * cos(lat * 0.105)) * 0.85
                a = mix(a, 0.95, cloud); h *= 1 - cloud
            }
        },
        World(id: "mars", group: "PLANETS", lines: [
            "MARS - SOL IV - 227.9 M KM FROM SOL",
            "R 3389.5 KM - DENSITY 3.934 G/CM3 - G 3.72 M/S2",
            "YEAR 686.98 D - DAY 24.62 H - 210 K MEAN"], roll: -25, start: -80, relief: 0.95) { t in
            let N = t.noise
            let dark = cover(t, [(8, 70, 11), (-5, 65, 7), (-22, 80, 10), (-28, 20, 15), (-5, -5, 9), (-28, -40, 12), (-25, -75, 8), (45, -30, 13), (-30, 135, 18), (-38, -150, 16), (-20, 110, 10), (50, 100, 11)], rough: 0.55)
            let hellas = dir(-42, 70)
            rock(t, tone: 0.62, bumps: 0.016, craters: 1300, max: 0.08, floor: -0.02, rim: 0.02) { $0.y < 0.15 ? 1 : 0.2 }
            t.paint { p, h, a in
                a -= 0.33 * dark(p); a += 0.15 * t.blob(p, hellas, 0.3, rough: 0.2)
                a = mix(a, 0.98, smooth(0.955, 0.975, abs(p.y) + 0.015 * N.fbm(p, 6, 3)))
            }
            for (la, lo, r) in [(18.6, -134, 0.1), (11, -104, 0.055), (1, -113, 0.055), (-9, -120, 0.055), (25, 147, 0.04)] as [(Float, Float, Float)] {
                let c = dir(la, lo)                                              // Olympus Mons, Tharsis, Elysium
                t.paint { p, h, a in
                    let d = angle(p, c) / r
                    guard d < 1.5 else { return }
                    h += r * 0.5 * smooth(1.15, 0, d) - r * 0.22 * smooth(0.22, 0.12, d); a += 0.1 * smooth(1.2, 0.9, d)
                }
            }
            let a0 = dir(-7, -95), a1 = dir(-13, -45), pole = simd_normalize(simd_cross(a0, a1)), mid = simd_normalize(a0 + a1)
            t.paint { p, h, a in                                                 // Valles Marineris
                guard simd_dot(p, mid) > 0.88 else { return }
                let along = smooth(0.9, 0.93, simd_dot(p, mid))
                let g = smooth(0.034, 0.014, abs(simd_dot(p, pole) + 0.02 * N.fbm(p, 6, 4))) * along
                h -= 0.045 * g; a -= 0.3 * g
            }
        },
        World(id: "jupiter", group: "PLANETS", lines: [
            "JUPITER - SOL V - 778.5 M KM FROM SOL",
            "R 69911 KM - DENSITY 1.326 G/CM3 - G 24.79 M/S2",
            "YEAR 4332.6 D - DAY 9.93 H - 165 K AT 1 BAR"], scale: 1.08, squash: 0.94, roll: -3, start: 55) { t in
            gas(t, [(90, 0.4), (62, 0.45), (50, 0.62), (44, 0.46), (36, 0.72), (28, 0.5), (22, 0.76), (17, 0.34), (9, 0.36), (6, 0.86), (-5, 0.84),
                    (-8, 0.36), (-18, 0.4), (-22, 0.78), (-31, 0.72), (-35, 0.48), (-42, 0.64), (-50, 0.44), (-62, 0.52), (-90, 0.38)],
                swirl: 4, storm: (-22, 35, 0.21, 0.2))                            // Great Red Spot
        },
        World(id: "saturn", group: "PLANETS", lines: [
            "SATURN - SOL VI - 1434 M KM FROM SOL",
            "R 58232 KM - DENSITY 0.687 G/CM3 - G 10.44 M/S2",
            "YEAR 10759 D - DAY 10.7 H - 134 K AT 1 BAR"], scale: 0.72, squash: 0.92, roll: 14, pitch: 20, ringed: true) { t in
            gas(t, [(90, 0.4), (75, 0.5), (62, 0.62), (48, 0.54), (38, 0.72), (26, 0.6), (14, 0.84), (-8, 0.86), (-16, 0.6), (-30, 0.7), (-45, 0.55), (-90, 0.45)], swirl: 1.2)
        },
        World(id: "uranus", group: "PLANETS", lines: [
            "URANUS - SOL VII - 2871 M KM FROM SOL",
            "R 25362 KM - DENSITY 1.27 G/CM3 - G 8.69 M/S2",
            "YEAR 30689 D - DAY 17.2 H RETROGRADE - 76 K AT 1 BAR"], squash: 0.98, roll: 82, pitch: 25, retrograde: true) { t in
            gas(t, [(90, 0.78), (60, 0.72), (42, 0.6), (10, 0.54), (-20, 0.5), (-90, 0.46)], swirl: 2.5, storm: (28, 30, 0.07, 0.98))
        },
        World(id: "neptune", group: "PLANETS", lines: [
            "NEPTUNE - SOL VIII - 4495 M KM FROM SOL",
            "R 24622 KM - DENSITY 1.638 G/CM3 - G 11.15 M/S2",
            "YEAR 60195 D - DAY 16.1 H - 72 K AT 1 BAR"], squash: 0.98, roll: -28, start: 10) { t in
            gas(t, [(90, 0.4), (50, 0.52), (30, 0.6), (8, 0.5), (-12, 0.6), (-28, 0.46), (-48, 0.58), (-70, 0.42), (-90, 0.4)], swirl: 3, storm: (-21, 25, 0.2, 0.2))
            let N = t.noise
            t.paint { p, _, a in a += 0.55 * smooth(0.35, 0.65, N.fbm(V3(p.x, p.y * 9, p.z), 2, 4)) * smooth(0.65, 0.3, abs(p.y)) }
        },
        World(id: "pluto", group: "PLANETS", lines: [
            "PLUTO - SOL IX EMERITUS - 5906 M KM FROM SOL",
            "R 1188.3 KM - DENSITY 1.854 G/CM3 - G 0.62 M/S2",
            "YEAR 90560 D - DAY 6.39 D RETROGRADE - 44 K MEAN"], pitch: 15, retrograde: true, start: 175) { t in
            let N = t.noise
            let belt = cover(t, [(-8, 110, 24), (-12, 75, 16), (-5, 145, 14), (-12, -120, 14), (-10, -85, 14), (-10, -45, 15)], rough: 0.5)
            let heart = cover(t, [(28, 170, 13), (12, 174, 11), (-4, 178, 8), (-16, -178, 5), (26, -160, 13), (12, -166, 11), (-2, -172, 8)], rough: 0.18)
            rock(t, tone: 0.6, vary: 0.16, bumps: 0.024, craters: 1100, max: 0.07) { 1 - heart($0) }
            t.paint { p, h, a in
                a -= 0.38 * belt(p); a += 0.14 * smooth(0.75, 0.9, p.y)
                let k = heart(p); a = mix(a, 0.86, k); h *= 1 - 0.85 * k         // Tombaugh Regio
            }
        },
    ]
}

/// Hand-simplified coastlines (lon, lat); noise roughens them when painted.
enum Coast {
    private static let polys: [[SIMD2<Float>]] = ([
        [-168,66, -156,71, -128,70, -95,72, -82,68, -94,59, -82,55, -78,62, -64,60, -56,52, -66,45, -70,42, -76,35, -81,30, -80,25, -84,30, -97,28, -97,21, -90,21, -87,16, -83,10, -78,8, -85,11, -95,16, -105,20, -113,31, -118,34, -124,41, -124,48, -135,58, -150,60, -165,55, -160,60],
        [-73,78, -58,76, -52,69, -44,60, -38,66, -22,71, -18,80, -35,83, -60,82],
        [-78,8, -72,12, -60,9, -50,0, -35,-6, -39,-15, -41,-22, -48,-27, -57,-37, -65,-42, -69,-52, -74,-52, -73,-38, -71,-20, -76,-14, -81,-5],
        [-17,15, -16,23, -9,32, -5,36, 10,37, 12,33, 20,31, 32,31, 36,23, 43,11, 51,11, 41,-2, 40,-15, 35,-22, 31,-29, 20,-35, 17,-29, 12,-17, 13,-5, 9,4, -7,5],
        [-9,37, -9,43, -1,44, -4,48, 4,51, 9,54, 9,57, 5,60, 14,68, 28,71, 45,67, 68,69, 80,73, 105,77, 135,72, 160,70, 179,68, 178,64, 163,58, 157,52, 160,61, 142,59, 136,54, 141,48, 130,42, 128,35, 122,39, 122,30, 115,23, 108,20, 108,11, 101,13, 104,2, 98,10, 94,17, 87,21, 80,14, 77,8, 73,18, 67,25, 57,26, 50,30, 59,22, 45,13, 35,28, 36,36, 27,37, 28,41, 23,38, 19,42, 13,45, 18,40, 16,38, 9,44, 0,40, -2,37],
        [114,-22, 122,-17, 131,-12, 136,-12, 137,-17, 142,-11, 147,-19, 153,-26, 150,-37, 140,-38, 131,-32, 115,-34],
        [95,5, 105,-3, 105,-6, 101,-3], [109,1, 117,7, 118,1, 115,-4, 110,-2], [131,-1, 141,-3, 150,-10, 138,-8],
        [44,-16, 50,-15, 47,-25, 44,-22], [-5,50, 1,51, 0,54, -3,59, -6,57], [130,32, 140,35, 142,41, 145,44, 141,45, 139,38],
        [167,-46, 174,-41, 178,-38, 173,-35, 173,-42], [-24,65, -14,65, -18,67], [-85,22, -75,20, -78,22],
        [-80,73, -62,66, -70,62, -88,70], [-125,72, -105,73, -115,69],
    ] as [[Float]]).map { f in stride(from: 0, to: f.count, by: 2).map { SIMD2(f[$0], f[$0 + 1]) } }
    private static let boxes = polys.map { p in (p.reduce(p[0]) { simd_min($0, $1) }, p.reduce(p[0]) { simd_max($0, $1) }) }

    static func isLand(lat: Float, lon: Float) -> Bool {
        for (poly, box) in zip(polys, boxes) where lon >= box.0.x && lon <= box.1.x && lat >= box.0.y && lat <= box.1.y {
            var inside = false, j = poly.count - 1
            for i in 0..<poly.count {
                let a = poly[i], b = poly[j]
                if (a.y > lat) != (b.y > lat) && lon < (b.x - a.x) * (lat - a.y) / (b.y - a.y) + a.x { inside.toggle() }
                j = i
            }
            if inside { return true }
        }
        return false
    }
}
