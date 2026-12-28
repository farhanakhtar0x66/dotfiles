import AppKit

/// The lock screen can't run third-party animation; it shows the system wallpaper. So Selene gives macOS a
/// still of the exact frame the globe parks on when the screen locks. Unlocking reveals that same frame
/// live, and the globe eases back into motion.
enum LockScreen {
    private static let d = UserDefaults.standard
    private static let folder = URL.applicationSupportDirectory.appending(path: "Selene", directoryHint: .isDirectory)

    /// On unless turned off in the menu.
    static var enabled: Bool { d.object(forKey: "lockScreen") == nil || d.bool(forKey: "lockScreen") }

    static func enable(_ on: Bool) throws {
        if !on { try restore() }
        d.set(on, forKey: "lockScreen")
    }

    /// Notes each screen's own wallpaper and how it was fitted, once, before replacing it.
    private static func remember() {
        var saved = d.dictionary(forKey: "previousWallpaper") ?? [:]
        for s in NSScreen.screens where saved[s.key] == nil {
            guard let url = NSWorkspace.shared.desktopImageURL(for: s), !url.path.hasPrefix(folder.path) else { continue }
            let o = NSWorkspace.shared.desktopImageOptions(for: s) ?? [:]
            var entry: [String: Any] = ["url": url.absoluteString]
            entry["scaling"] = (o[.imageScaling] as? NSNumber)?.intValue
            entry["clipping"] = (o[.allowClipping] as? NSNumber)?.boolValue
            saved[s.key] = entry
        }
        d.set(saved, forKey: "previousWallpaper")
    }

    /// Puts back the wallpaper that was there before Selene.
    static func restore() throws {
        let saved = d.dictionary(forKey: "previousWallpaper") ?? [:]
        for s in NSScreen.screens {
            guard let e = saved[s.key] as? [String: Any], let url = (e["url"] as? String).flatMap(URL.init(string:)) else { continue }
            var o: [NSWorkspace.DesktopImageOptionKey: Any] = [:]
            if let v = e["scaling"] as? Int { o[.imageScaling] = NSNumber(value: v) }
            if let v = e["clipping"] as? Bool { o[.allowClipping] = NSNumber(value: v) }
            try NSWorkspace.shared.setDesktopImageURL(url, for: s, options: o)
        }
        d.removeObject(forKey: "previousWallpaper")
        try? FileManager.default.removeItem(at: folder)
    }

    /// Writes one still per screen and makes it the system wallpaper. A new name each time, because macOS
    /// ignores a changed file at an unchanged path.
    static func update(_ walls: [Wallpaper], center: Int) {
        guard enabled else { return }
        remember()
        let stills = walls.compactMap { w in w.screen.map { ($0, w.still(center: center)) } }
        DispatchQueue.global(qos: .utility).async {
            let fm = FileManager.default
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let old = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            let written = stills.compactMap { screen, image -> (NSScreen, URL)? in
                let url = folder.appending(path: "\(UUID().uuidString).png")
                guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]),
                      (try? png.write(to: url)) != nil else { return nil }
                return (screen, url)
            }
            DispatchQueue.main.async {
                guard enabled else { written.forEach { try? fm.removeItem(at: $0.1) }; return }
                for (screen, url) in written {
                    let fill: [NSWorkspace.DesktopImageOptionKey: Any] = [
                        .imageScaling: NSNumber(value: NSImageScaling.scaleProportionallyUpOrDown.rawValue), .allowClipping: true]
                    do { try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: fill) } catch { NSLog("Selene: wallpaper not set: \(error)") }
                }
                if written.count == stills.count { old.forEach { try? fm.removeItem(at: $0) } }
                releaseFreedMemory()
            }
        }
    }
}

private extension NSScreen {
    var key: String { "\(deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] ?? 0)" }
}
