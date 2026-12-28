import AppKit
import ServiceManagement

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var status: NSStatusItem!
    private var walls: [Wallpaper] = []
    private var texture: Texture?
    private var textureID = ""
    private var timer: DispatchSourceTimer?
    private var link: CADisplayLink?
    private var driver = Driver.none
    private var lastFrame = 0.0, sinceTwinkle = 0.0
    private var shuffleTimer: Timer?
    /// Texture column facing the viewer, in texels.
    private var center = 0.0
    private var fade: Int32 = 256
    /// Reasons the whole app is stopped: "display", "session", "lock".
    private var suspended: Set<String> = []
    /// 0...1 multiplier on rotation speed, so motion eases in after any pause.
    private var pace = 0.0
    private var watcher: Timer?
    private var mouseMonitor: Any?
    private lazy var gallery = Gallery(pick: { [unowned self] in choose($0) }, menu: { [unowned self] in makeMenu() })

    func applicationDidFinishLaunching(_ n: Notification) {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName: "moon.fill", accessibilityDescription: "Selene")
        status.menu = makeMenu()

        let nc = NotificationCenter.default, ws = NSWorkspace.shared.notificationCenter
        nc.addObserver(self, selector: #selector(rebuild), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        nc.addObserver(self, selector: #selector(updateTimer), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        nc.addObserver(self, selector: #selector(updateTimer), name: .NSProcessInfoPowerStateDidChange, object: nil)
        func on(_ c: NotificationCenter, _ name: NSNotification.Name, _ run: @escaping () -> Void) {
            c.addObserver(forName: name, object: nil, queue: .main) { _ in run() }
        }
        on(ws, NSWorkspace.screensDidSleepNotification) { [unowned self] in suspend("display") }
        on(ws, NSWorkspace.screensDidWakeNotification) { [unowned self] in resume("display") }
        on(ws, NSWorkspace.sessionDidResignActiveNotification) { [unowned self] in suspend("session") }
        on(ws, NSWorkspace.sessionDidBecomeActiveNotification) { [unowned self] in resume("session") }
        let locks = DistributedNotificationCenter.default()
        on(locks, .init("com.apple.screenIsLocked")) { [unowned self] in park(); suspend("lock") }
        on(locks, .init("com.apple.screenIsUnlocked")) { [unowned self] in resume("lock") }
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didHideApplicationNotification,
                     NSWorkspace.didUnhideApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.activeSpaceDidChangeNotification] {
            on(ws, name) { [unowned self] in checkCoverage(); checkCoverage(after: 0.35) }
        }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [unowned self] _ in checkCoverage(after: 0.1) }
        load(Settings.world)
        scheduleShuffle()
        if !Settings.welcomed { Settings.welcomed = true; gallery.open() }
    }

    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { gallery.open(); return false }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }

    // MARK: World

    private func choose(_ world: World) {
        guard world.id != textureID else { return }
        Settings.world = world
        load(world)
        gallery.sync()
    }

    private func load(_ world: World) {
        DispatchQueue.global(qos: .userInitiated).async {
            let t = world.texture(width: 1024)
            DispatchQueue.main.async { [self] in
                guard Settings.world.id == world.id else { return }              // superseded by a later pick
                texture = t; textureID = world.id
                center = Double(world.startColumn(t.w)); fade = 0
                rebuild()
                releaseFreedMemory()
            }
        }
    }

    @objc private func rebuild() {
        guard let texture, let world = World.find(textureID) else { return }
        let old = walls
        walls = NSScreen.screens.compactMap { Wallpaper(screen: $0, world: world, texture: texture) }
        for w in walls { w.draw(center: Int(center * 256), fade: fade, twinkle: false); w.show() }
        old.forEach { $0.close() }
        LockScreen.update(walls, center: parked)
        checkCoverage()
        stopDriver()                                                             // screens may have changed
        updateTimer()
    }

    // MARK: Animation

    private enum Driver: Equatable { case none, timer(Double), display(Float) }

    /// Eco ticks a coalescable timer once per texel; 30 and 60 fps follow the display's refresh.
    /// Nothing runs at all while the desktop is covered, the display sleeps, or rotation is off.
    @objc private func updateTimer() {
        var want = Driver.none
        updateWatcher()
        if suspended.isEmpty, let texture, walls.contains(where: \.isVisible), fade < 256 || Settings.speed != .still {
            if lowPower || Settings.rate == .eco {
                want = .timer(fade < 256 ? 1.0 / 30 : Settings.speed.period / Double(texture.w) * (lowPower ? 2 : 1))
            } else { want = .display(Settings.rate.fps) }
        }
        guard want != driver else { return }
        stopDriver()
        driver = want
        switch want {
        case .none: break
        case .timer(let interval):
            let t = DispatchSource.makeTimerSource(queue: .main)
            t.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(Int(interval * 150)))
            t.setEventHandler { [unowned self] in advance(interval) }
            t.resume()
            timer = t
        case .display(let fps):
            guard let screen = walls.first(where: \.isVisible)?.screen ?? NSScreen.main else { driver = .none; return }
            let l = screen.displayLink(target: self, selector: #selector(refresh(_:)))
            l.preferredFrameRateRange = CAFrameRateRange(minimum: fps, maximum: fps, preferred: fps)
            l.add(to: .main, forMode: .common)
            link = l; lastFrame = 0
        }
    }
    private func stopDriver() {
        timer?.cancel(); timer = nil
        link?.invalidate(); link = nil
        driver = .none; pace = 0
    }
    private var lowPower: Bool { ProcessInfo.processInfo.isLowPowerModeEnabled }

    @objc private func refresh(_ l: CADisplayLink) {
        let dt = lastFrame == 0 ? 0 : min(l.timestamp - lastFrame, 0.1)
        lastFrame = l.timestamp
        advance(dt)
    }

    private func advance(_ dt: Double) {
        guard let texture, let world = World.find(textureID) else { return }
        let w = Double(texture.w), fading = fade < 256
        if fading { fade = min(fade + Int32(max(dt, 0.001) * 360), 256) }
        if Settings.speed != .still {
            pace = min(pace + dt / 1.6, 1)
            let step = dt * pace * pace * (3 - 2 * pace) * w / Settings.speed.period
            center = (center + (world.retrograde ? step : -step) + w).truncatingRemainder(dividingBy: w)
        }
        sinceTwinkle += dt
        let twinkle = !fading && sinceTwinkle > 0.13
        if twinkle { sinceTwinkle = 0 }
        for wall in walls where wall.isVisible { wall.draw(center: Int(center * 256), fade: fade, twinkle: twinkle) }
        if fading && fade == 256 { updateTimer() }
    }

    // MARK: Pausing

    private func suspend(_ why: String) { suspended.insert(why); updateTimer() }
    private func resume(_ why: String) { suspended.remove(why); checkCoverage(); updateTimer() }

    /// Texture position of the frame shared with the lock screen, in 1/256 texel.
    private var parked: Int { (World.find(textureID)?.startColumn(texture?.w ?? 1024) ?? 0) << 8 }
    /// Moves to the lock screen's frame, so unlocking picks up exactly where that image is.
    private func park() {
        guard LockScreen.enabled, texture != nil else { return }
        center = Double(parked) / 256; fade = 256
        for w in walls { w.draw(center: parked, fade: 256, twinkle: false) }
    }

    /// Window moves have no public notification, so besides reacting to app and space switches this looks once a second.
    private func updateWatcher() {
        let need = Settings.pauseCovered && suspended.isEmpty && Settings.speed != .still && walls.contains(where: \.isOnScreen)
        if !need { watcher?.invalidate(); watcher = nil } else if watcher == nil {
            watcher = .scheduledTimer(withTimeInterval: 1, repeats: true) { [unowned self] _ in checkCoverage() }
            watcher?.tolerance = 0.3
        }
    }
    private func checkCoverage(after delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.checkCoverage() }
    }
    private func checkCoverage() {
        guard suspended.isEmpty else { return }
        let windows = Settings.pauseCovered ? Coverage.windows() : []
        var changed = false
        for w in walls where w.updateCoverage(windows) { changed = true }
        if changed { updateTimer() }
    }

    private func scheduleShuffle() {
        shuffleTimer?.invalidate(); shuffleTimer = nil
        let s = Settings.shuffle.interval
        guard s > 0 else { return }
        shuffleTimer = .scheduledTimer(withTimeInterval: s, repeats: true) { [unowned self] _ in
            choose(World.all.filter { $0.id != Settings.world.id }.randomElement()!)
        }
        shuffleTimer?.tolerance = s / 20
    }

    // MARK: Menu

    private func makeMenu() -> NSMenu { let m = NSMenu(); m.delegate = self; return m }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(Item("Choose World…") { [unowned self] in gallery.open() })
        menu.addItem(submenu("Worlds", World.groups.map { group in
            submenu(group.capitalized, World.all.filter { $0.group == group }.map { w in
                Item(w.name.capitalized, on: w.id == Settings.world.id) { [unowned self] in choose(w) }
            })
        }))
        menu.addItem(Item("Next World") { [unowned self] in
            let i = World.all.firstIndex { $0.id == Settings.world.id } ?? 0
            choose(World.all[(i + 1) % World.all.count])
        })
        menu.addItem(.separator())
        menu.addItem(choices("Rotation", Speed.self, Settings.speed) { [unowned self] in Settings.speed = $0; updateTimer() })
        menu.addItem(choices("Frame Rate", Rate.self, Settings.rate) { [unowned self] in Settings.rate = $0; updateTimer() })
        menu.addItem(choices("Pixel Size", Metrics.Grain.self, Settings.grain) { [unowned self] in Settings.grain = $0; rebuild() })
        menu.addItem(choices("Colour", Tint.self, Settings.tint) { [unowned self] in Settings.tint = $0; rebuild() })
        menu.addItem(choices("Shuffle", Shuffle.self, Settings.shuffle) { [unowned self] in Settings.shuffle = $0; scheduleShuffle() })
        menu.addItem(Item("Show Caption", on: Settings.caption) { [unowned self] in Settings.caption.toggle(); rebuild() })
        menu.addItem(Item("Show Stars", on: Settings.stars) { [unowned self] in Settings.stars.toggle(); rebuild() })
        menu.addItem(Item("Pause When Covered", on: Settings.pauseCovered) { [unowned self] in
            Settings.pauseCovered.toggle(); checkCoverage(); updateTimer()
        })
        menu.addItem(Item("Match Lock Screen", on: LockScreen.enabled) { [unowned self] in
            do { try LockScreen.enable(!LockScreen.enabled); LockScreen.update(walls, center: parked) }
            catch { NSAlert(error: error).runModal() }
        })
        menu.addItem(.separator())
        let login = SMAppService.mainApp.status == .enabled
        menu.addItem(Item("Open at Login", on: login) {
            do { if login { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() } }
            catch { NSAlert(error: error).runModal() }
        })
        menu.addItem(Item("Quit Selene") { NSApp.terminate(nil) })
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: ""), m = NSMenu()
        items.forEach(m.addItem); item.submenu = m
        return item
    }
    private func choices<T: CaseIterable & RawRepresentable>(_ title: String, _: T.Type, _ now: T, _ set: @escaping (T) -> Void) -> NSMenuItem where T.RawValue == String {
        submenu(title, T.allCases.map { v in Item(v.rawValue.capitalized, on: v.rawValue == now.rawValue) { set(v) } })
    }
}

/// Hands the terrain generator's scratch pages back to the system instead of letting malloc cache them.
func releaseFreedMemory() { DispatchQueue.main.async { malloc_zone_pressure_relief(nil, 0) } }

/// Menu item that runs a closure.
private final class Item: NSMenuItem {
    private let run: () -> Void
    init(_ title: String, on: Bool = false, _ run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self; state = on ? .on : .off
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func fire() { run() }
}
