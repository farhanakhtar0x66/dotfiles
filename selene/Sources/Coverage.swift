import AppKit

/// Decides whether windows hide enough of the wallpaper to stop drawing it.
///
/// macOS only reports a window as occluded when every pixel is covered, which never happens with tiling
/// gaps, so this looks at the shapes that matter: the globe and the caption.
enum Coverage {
    /// Share of either shape that may still peek out (gaps between tiles) while counting as hidden.
    private static let tolerance = 0.12

    /// Frames of ordinary app windows on screen, in global top-left coordinates.
    /// Helpers such as window-border overlays span the screen but are see-through, so only Dock apps count.
    static func windows() -> [CGRect] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]] ?? []
        var regular: [pid_t: Bool] = [:]
        return list.compactMap { w in
            guard w[kCGWindowLayer] as? Int == 0, (w[kCGWindowAlpha] as? Double ?? 1) > 0.5,
                  let pid = w[kCGWindowOwnerPID] as? pid_t, let bounds = w[kCGWindowBounds] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else { return nil }
            if regular[pid] == nil { regular[pid] = NSRunningApplication(processIdentifier: pid)?.activationPolicy == .regular }
            return regular[pid]! ? rect : nil
        }
    }

    static func hides(globe: CGRect, caption: CGRect?, by windows: [CGRect]) -> Bool {
        guard !windows.isEmpty else { return false }
        return visible(globe, round: true, windows) <= tolerance && (caption.map { visible($0, round: false, windows) } ?? 0) <= tolerance
    }

    /// Fraction of a shape left uncovered, sampled on a grid.
    private static func visible(_ r: CGRect, round: Bool, _ windows: [CGRect]) -> Double {
        let nx = 24, ny = round ? 24 : 4
        var seen = 0, total = 0
        for i in 0..<nx {
            for j in 0..<ny {
                let u = (Double(i) + 0.5) / Double(nx), v = (Double(j) + 0.5) / Double(ny)
                if round && hypot(u - 0.5, v - 0.5) > 0.5 { continue }
                total += 1
                let p = CGPoint(x: r.minX + r.width * u, y: r.minY + r.height * v)
                if !windows.contains(where: { $0.contains(p) }) { seen += 1 }
            }
        }
        return Double(seen) / Double(total)
    }
}
