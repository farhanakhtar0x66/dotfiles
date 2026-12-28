import AppKit

/// Grid of every world. Thumbnails exist only while the window is open.
final class Gallery: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var tiles: [Tile] = []
    private let pick: (World) -> Void
    private let menu: () -> NSMenu

    init(pick: @escaping (World) -> Void, menu: @escaping () -> NSMenu) { self.pick = pick; self.menu = menu }

    func open() {
        if window == nil { build() }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        sync()
    }
    func sync() { for t in tiles { t.chosen = t.world.id == Settings.world.id } }

    func windowWillClose(_ n: Notification) {
        tiles = []
        window?.contentView = nil
        window = nil
        releaseFreedMemory()
    }

    private func build() {
        let cols = 8, tw: CGFloat = 122, th: CGFloat = 122, pad: CGFloat = 14
        let rows = (World.all.count + cols - 1) / cols
        let size = NSSize(width: CGFloat(cols) * tw + pad * 2, height: CGFloat(rows) * th + pad * 2 + 24)
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.title = "Selene"; w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden
        w.isReleasedWhenClosed = false; w.isMovableByWindowBackground = true
        w.backgroundColor = .black; w.appearance = NSAppearance(named: .darkAqua)
        w.delegate = self
        let view = NSView(frame: NSRect(origin: .zero, size: size))
        for (i, world) in World.all.enumerated() {
            let t = Tile(world, NSRect(x: pad + CGFloat(i % cols) * tw, y: pad + CGFloat(rows - 1 - i / cols) * th, width: tw - 4, height: th - 4))
            t.target = self; t.action = #selector(tap(_:)); t.menu = menu()
            view.addSubview(t); tiles.append(t)
        }
        view.menu = menu()
        w.contentView = view
        w.center()
        window = w

        let pending = tiles
        DispatchQueue.global(qos: .userInitiated).async {
            for t in pending {
                let image = Gallery.thumbnail(t.world)
                DispatchQueue.main.async { t.image = image }
            }
        }
    }

    @objc private func tap(_ t: Tile) { pick(t.world); sync() }

    private static func thumbnail(_ world: World) -> NSImage {
        let g = Globe(world: world, texture: world.texture(width: 256), unit: 36)
        let globe = g.image(center: world.startColumn(256) << 8, ink: 0xFFF2F2F2), label = Font.image([world.name], ink: 0xFFB0B0B0)
        return NSImage(size: NSSize(width: 114, height: 108), flipped: false) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.interpolationQuality = .none
            c.draw(globe, in: CGRect(x: (114 - g.width) / 2, y: 22 + (84 - g.height) / 2, width: g.width, height: g.height))
            c.draw(label, in: CGRect(x: (114 - label.width) / 2, y: 6, width: label.width, height: label.height))
            return true
        }
    }
}

private final class Tile: NSButton {
    let world: World
    var chosen = false { didSet { restyle() } }
    private var hover = false { didSet { restyle() } }

    init(_ world: World, _ frame: NSRect) {
        self.world = world
        super.init(frame: frame)
        setButtonType(.momentaryChange); isBordered = false; title = ""; imagePosition = .imageOnly
        wantsLayer = true; layer?.borderWidth = 1
        toolTip = world.lines.joined(separator: "\n")
        setAccessibilityLabel(world.name.capitalized)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        restyle()
    }
    required init?(coder: NSCoder) { fatalError() }
    override func mouseEntered(with event: NSEvent) { hover = true }
    override func mouseExited(with event: NSEvent) { hover = false }
    private func restyle() {
        layer?.borderColor = NSColor(white: chosen ? 0.95 : hover ? 0.4 : 0, alpha: 1).cgColor
        setAccessibilityValue(chosen ? "Selected" : nil)
    }
}
