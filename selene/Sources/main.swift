import AppKit

private let args = CommandLine.arguments
private func savePNG(_ image: CGImage, _ path: String) {
    try! NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

if args.count >= 4, args[1] == "--snapshot", let world = World.find(args[2]) {
    // Selene --snapshot <world> <out.png> [width height [column [fine|classic|chunky]]]
    let W = args.count > 5 ? Int(args[4]) ?? 2560 : 2560, H = args.count > 5 ? Int(args[5]) ?? 1664 : 1664
    savePNG(snapshot(world, W, H, grain: args.count > 7 ? .init(rawValue: args[7]) ?? .classic : .classic, column: args.count > 6 ? Int(args[6]) : nil), args[3])
} else if args.count == 2, args[1] == "--restore-wallpaper" {
    do { try LockScreen.restore() } catch { fputs("\(error.localizedDescription)\n", stderr); exit(1) }
} else if args.count == 3, args[1] == "--icon" {
    let g = Globe(world: World.all[0], texture: World.all[0].texture(width: 512), unit: 40)
    let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .none
    c.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil))
    c.setFillColor(CGColor(gray: 0.02, alpha: 1)); c.fillPath()
    let k = 8
    c.draw(g.image(center: 320 << 8, ink: 0xFFF2F2F2), in: CGRect(x: 512 - g.width * k / 2, y: 512 - g.height * k / 2, width: g.width * k, height: g.height * k))
    savePNG(c.makeImage()!, args[2])
} else {
    let app = NSApplication.shared, delegate = App()
    // A second copy would stack another wallpaper on top; hand over to the running one instead.
    let twins = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "-")
    if twins.contains(where: { $0 != .current }) { exit(0) }
    app.setActivationPolicy(.accessory)
    app.delegate = delegate
    app.run()
}
