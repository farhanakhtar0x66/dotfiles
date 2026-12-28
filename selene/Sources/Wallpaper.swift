import AppKit
import IOSurface

/// One borderless window sitting between the real wallpaper and the desktop icons.
///
/// Stars and caption are uploaded once as tiny images and scaled up by the compositor. Only the
/// globe's small surface changes, so each frame dirties just that part of the screen.
final class Wallpaper {
    private let window: NSWindow
    private let globe: Globe
    private let surfaces: [IOSurface]
    private var front = 0
    private let globeLayer = CALayer()
    private var covers: [CALayer] = []
    private var stars: [Star] = []
    private let layout: Layout, scale: CGFloat
    private let ink: UInt32
    private var layers: [(CGImage, CGRect)] = []
    private var captionRect: CGRect?

    var screen: NSScreen? { window.screen }
    /// Set by `updateCoverage`; false while windows hide both the globe and the caption.
    private(set) var isUncovered = true
    var isVisible: Bool { window.occlusionState.contains(.visible) && isUncovered }
    var isOnScreen: Bool { window.occlusionState.contains(.visible) }

    init?(screen: NSScreen, world: World, texture: Texture) {
        let frame = screen.frame
        scale = screen.backingScaleFactor
        layout = Layout(width: Int(frame.width * scale), height: Int(frame.height * scale), grain: Settings.grain)
        ink = Settings.tint.ink
        globe = Globe(world: world, texture: texture, unit: layout.unit)

        let w = globe.width, h = globe.height
        surfaces = (0..<3).compactMap { _ in
            IOSurface(properties: [.width: w, .height: h, .bytesPerElement: 4, .bytesPerRow: w * 4,
                                   .pixelFormat: kCVPixelFormatType_32BGRA])
        }
        guard surfaces.count == 3, surfaces[0].bytesPerRow == w * 4 else { return nil }
        for s in surfaces {
            if let srgb = CGColorSpace(name: CGColorSpace.sRGB)?.copyPropertyList() { IOSurfaceSetValue(s, kIOSurfaceColorSpace, srgb) }
            s.lock(options: [], seed: nil)
            globe.prepare(s.baseAddress.assumingMemoryBound(to: UInt32.self), ink: ink, paper: 0)
            s.unlock(options: [], seed: nil)
        }

        window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        window.ignoresMouseEvents = true
        window.hasShadow = false
        window.animationBehavior = .none
        window.backgroundColor = .black
        window.title = "Selene wallpaper"

        let root = CALayer(), view = NSView(frame: NSRect(origin: .zero, size: frame.size))
        root.backgroundColor = .black; root.isOpaque = true
        view.layer = root; view.wantsLayer = true
        window.contentView = view

        func add(_ layer: CALayer, _ r: CGRect) {
            // Layout is top-down in pixels, layers are bottom-up in points.
            layer.frame = CGRect(x: r.minX / scale, y: frame.height - r.maxY / scale, width: r.width / scale, height: r.height / scale)
            layer.magnificationFilter = .nearest; layer.contentsGravity = .resize
            root.addSublayer(layer)
        }
        func add(_ image: CGImage, _ r: CGRect) {
            let layer = CALayer(); layer.contents = image
            add(layer, r); layers.append((image, r))
        }
        if Settings.stars {
            stars = starfield(layout.cols, layout.rows)
            add(starImage(stars, layout, ink: ink), layout.stars)
            covers = (0..<14).map { _ in
                let c = CALayer(); c.backgroundColor = .black
                add(c, CGRect(x: -100, y: -100, width: layout.cell, height: layout.cell))
                return c
            }
        }
        add(globeLayer, layout.globe(globe))
        if Settings.caption {
            let text = Font.image(world.lines, ink: ink), dock = screen.visibleFrame.minY - frame.minY
            let r = layout.caption(text, dock: dock > 0 ? Int((dock + 14) * scale) : 0)
            add(text, r); captionRect = r
        }
    }

    /// What this screen shows with the globe parked at `center`, as a device-resolution image.
    func still(center: Int) -> CGImage { layout.compose(layers + [(globe.image(center: center, ink: ink), layout.globe(globe))]) }

    /// `windows` are in global top-left coordinates. Returns true if the answer changed.
    func updateCoverage(_ windows: [CGRect]) -> Bool {
        let top = (NSScreen.screens.first?.frame.maxY ?? 0) - window.frame.maxY
        func global(_ r: CGRect) -> CGRect {
            CGRect(x: window.frame.minX + r.minX / scale, y: top + r.minY / scale, width: r.width / scale, height: r.height / scale)
        }
        let now = !Coverage.hides(globe: global(layout.globe(globe)), caption: captionRect.map(global), by: windows)
        defer { isUncovered = now }
        return now != isUncovered
    }

    func show() { window.orderFront(nil) }
    func close() { window.orderOut(nil); window.contentView = nil; window.close() }

    func draw(center: Int, fade: Int32, twinkle: Bool) {
        let s = surfaces[front]
        front = (front + 1) % surfaces.count
        s.lock(options: [], seed: nil)
        globe.render(s.baseAddress.assumingMemoryBound(to: UInt32.self), center: center, fade: fade, ink: ink, paper: 0xFF000000)
        s.unlock(options: [], seed: nil)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        globeLayer.contents = s
        // Twinkle: a black square hops onto a random star, hiding it for a moment.
        if twinkle, let cover = covers.randomElement(), let star = stars.randomElement() {
            let half = 0.5, u = CGFloat(layout.cell) / scale
            cover.position = CGPoint(x: (CGFloat(star.x) + half) * u, y: window.frame.height - (CGFloat(star.y) + half) * u)
        }
        CATransaction.commit()
    }
}
