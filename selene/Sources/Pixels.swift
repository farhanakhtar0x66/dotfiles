import AppKit

/// 5x7 bitmap font: seven rows per glyph, five bits per row.
enum Font {
    static let advance = 6, lineHeight = 10
    private static let glyphs: [Character: [UInt8]] = [
        "A": [14,17,17,31,17,17,17], "B": [30,17,17,30,17,17,30], "C": [14,17,16,16,16,17,14], "D": [30,17,17,17,17,17,30],
        "E": [31,16,16,30,16,16,31], "F": [31,16,16,30,16,16,16], "G": [14,17,16,23,17,17,14], "H": [17,17,17,31,17,17,17],
        "I": [14,4,4,4,4,4,14], "J": [7,2,2,2,2,18,12], "K": [17,18,20,24,20,18,17], "L": [16,16,16,16,16,16,31],
        "M": [17,27,21,21,17,17,17], "N": [17,17,25,21,19,17,17], "O": [14,17,17,17,17,17,14], "P": [30,17,17,30,16,16,16],
        "Q": [14,17,17,17,21,18,13], "R": [30,17,17,30,20,18,17], "S": [15,16,16,14,1,1,30], "T": [31,4,4,4,4,4,4],
        "U": [17,17,17,17,17,17,14], "V": [17,17,17,17,17,10,4], "W": [17,17,17,21,21,21,10], "X": [17,17,10,4,10,17,17],
        "Y": [17,17,10,4,4,4,4], "Z": [31,1,2,4,8,16,31],
        "0": [14,17,19,21,25,17,14], "1": [4,12,4,4,4,4,14], "2": [14,17,1,2,4,8,31], "3": [31,2,4,2,1,17,14],
        "4": [2,6,10,18,31,2,2], "5": [31,16,30,1,1,17,14], "6": [6,8,16,30,17,17,14], "7": [31,1,2,4,8,8,8],
        "8": [14,17,17,14,17,17,14], "9": [14,17,17,15,1,2,12],
        "-": [0,0,0,31,0,0,0], ".": [0,0,0,0,0,12,12], "/": [0,1,2,4,8,16,0], ":": [0,12,12,0,12,12,0],
    ]

    /// Centred lines of text as a 1-bit pixel image.
    static func image(_ lines: [String], ink: UInt32, paper: UInt32 = 0) -> CGImage {
        let w = max(1, (lines.map(\.count).max() ?? 0) * advance - 1), h = lines.count * lineHeight - 3
        var px = [UInt32](repeating: paper, count: w * h)
        for (l, line) in lines.enumerated() {
            var x = (w - (line.count * advance - 1)) / 2
            for ch in line {
                if let g = glyphs[ch] {
                    for r in 0..<7 { for c in 0..<5 where g[r] >> (4 - c) & 1 == 1 { px[(l * lineHeight + r) * w + x + c] = ink } }
                }
                x += advance
            }
        }
        return makeImage(px, w, h)
    }
}

/// BGRA premultiplied pixels to a CGImage.
func makeImage(_ px: [UInt32], _ w: Int, _ h: Int) -> CGImage {
    let data = px.withUnsafeBytes { Data($0) } as CFData
    return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                   space: CGColorSpace(name: CGColorSpace.sRGB)!,
                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                   provider: CGDataProvider(data: data)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
}

func shade(_ ink: UInt32, _ k: Float) -> UInt32 {
    func c(_ s: UInt32) -> UInt32 { UInt32(Float((ink >> s) & 255) * k) << s }
    return 0xFF000000 | c(16) | c(8) | c(0)
}

struct Star { var x, y: Int; var level: Float }

/// About one star per 170 pixels, mostly faint.
func starfield(_ w: Int, _ h: Int) -> [Star] {
    var rng = RNG(2024)
    return (0..<(w * h / 170)).map { _ in
        Star(x: Int(rng.next() % UInt64(w)), y: Int(rng.next() % UInt64(h)), level: 0.22 + 0.78 * pow(rng.unit(), 2.6))
    }
}

/// Where everything sits, in device pixels from the top left. Shared by the live window and stills so they match.
struct Layout {
    let size: (w: Int, h: Int)
    let cell: Int, cols: Int, rows: Int, unit: Float
    let textPixel: Int

    init(width: Int, height: Int, grain: Metrics.Grain) {
        size = (width, height)
        cell = Metrics.cell(height, grain)
        cols = (width + cell - 1) / cell; rows = (height + cell - 1) / cell
        unit = Float(height / cell) * Metrics.radius
        // Fine dots keep the classic text size; anything smaller is unreadable.
        textPixel = Metrics.textPixel(max(cell, Metrics.cell(height, .classic)))
    }
    var stars: CGRect { CGRect(x: 0, y: 0, width: cols * cell, height: rows * cell) }
    func globe(_ g: Globe) -> CGRect {
        CGRect(x: (cols - g.width) / 2 * cell, y: (rows - g.height) / 2 * cell, width: g.width * cell, height: g.height * cell)
    }
    /// `dock` is the height taken by the Dock, which the caption stays clear of.
    func caption(_ text: CGImage, dock: Int) -> CGRect {
        let w = text.width * textPixel, h = text.height * textPixel
        return CGRect(x: (size.w - w) / 2, y: size.h - max(size.h / 25, dock) - h, width: w, height: h)
    }

    /// Flattens the layers into one device-resolution image.
    func compose(_ layers: [(CGImage, CGRect)]) -> CGImage {
        let c = CGContext(data: nil, width: size.w, height: size.h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        c.interpolationQuality = .none
        for (image, r) in layers { c.draw(image, in: CGRect(x: r.minX, y: CGFloat(size.h) - r.maxY, width: r.width, height: r.height)) }
        return c.makeImage()!
    }
}

func starImage(_ stars: [Star], _ l: Layout, ink: UInt32) -> CGImage {
    var px = [UInt32](repeating: 0xFF000000, count: l.cols * l.rows)
    for s in stars { px[s.y * l.cols + s.x] = shade(ink, s.level) }
    return makeImage(px, l.cols, l.rows)
}

extension Globe {
    func image(center: Int, ink: UInt32) -> CGImage {
        var px = [UInt32](repeating: 0, count: width * height)
        px.withUnsafeMutableBufferPointer {
            prepare($0.baseAddress!, ink: ink, paper: 0)
            render($0.baseAddress!, center: center, ink: ink, paper: 0xFF000000)
        }
        return makeImage(px, width, height)
    }
}

/// Used by `--snapshot`.
func snapshot(_ world: World, _ W: Int, _ H: Int, grain: Metrics.Grain, column: Int?) -> CGImage {
    let l = Layout(width: W, height: H, grain: grain), ink = Tint.white.ink
    let g = Globe(world: world, texture: world.texture(width: 1024), unit: l.unit), text = Font.image(world.lines, ink: ink)
    return l.compose([(starImage(starfield(l.cols, l.rows), l, ink: ink), l.stars),
                      (g.image(center: (column ?? world.startColumn(1024)) << 8, ink: ink), l.globe(g)),
                      (text, l.caption(text, dock: 0))])
}

/// Proportions taken from the reference frame.
enum Metrics {
    static let radius: Float = 0.303
    enum Grain: String, CaseIterable { case fine, classic, chunky }
    static func cell(_ deviceHeight: Int, _ g: Grain) -> Int {
        let rows: Double = g == .fine ? 640 : g == .classic ? 400 : 240
        return max(1, Int((Double(deviceHeight) / rows).rounded()))
    }
    static func textPixel(_ cell: Int) -> Int { max(1, Int((Double(cell) * 0.7).rounded())) }
}

enum Tint: String, CaseIterable {
    case white, amber, green, ice
    var ink: UInt32 {
        switch self { case .white: 0xFFF2F2F2; case .amber: 0xFFFFB454; case .green: 0xFF7CF2A0; case .ice: 0xFFA9D4FF }
    }
}

extension World {
    func startColumn(_ width: Int) -> Int { ((Int(start / 360 * Float(width)) % width) + width) % width }
}
