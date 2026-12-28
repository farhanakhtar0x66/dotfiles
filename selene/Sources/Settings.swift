import Foundation

enum Speed: String, CaseIterable {
    case still, slow, normal, fast
    /// Seconds per full rotation.
    var period: Double { switch self { case .still: 0; case .slow: 180; case .normal: 70; case .fast: 30 } }
}
enum Rate: String, CaseIterable {
    case eco, thirty = "30 fps", sixty = "60 fps"
    /// Eco has no fixed rate: it redraws once per texel of rotation, about 15 times a second.
    var fps: Float { switch self { case .eco: 0; case .thirty: 30; case .sixty: 60 } }
}
enum Shuffle: String, CaseIterable {
    case never, hourly, daily
    var interval: Double { switch self { case .never: 0; case .hourly: 3600; case .daily: 86400 } }
}

enum Settings {
    private static let d = UserDefaults.standard
    private static func get<T: RawRepresentable>(_ key: String, _ fallback: T) -> T where T.RawValue == String {
        d.string(forKey: key).flatMap(T.init(rawValue:)) ?? fallback
    }
    static var world: World {
        get { d.string(forKey: "world").flatMap(World.find) ?? World.all[0] }
        set { d.set(newValue.id, forKey: "world") }
    }
    static var speed: Speed { get { get("speed", .normal) } set { d.set(newValue.rawValue, forKey: "speed") } }
    static var rate: Rate { get { get("rate", .sixty) } set { d.set(newValue.rawValue, forKey: "rate") } }
    static var grain: Metrics.Grain { get { get("grain", .classic) } set { d.set(newValue.rawValue, forKey: "grain") } }
    static var tint: Tint { get { get("tint", .white) } set { d.set(newValue.rawValue, forKey: "tint") } }
    static var shuffle: Shuffle { get { get("shuffle", .never) } set { d.set(newValue.rawValue, forKey: "shuffle") } }
    static var caption: Bool { get { !d.bool(forKey: "hideCaption") } set { d.set(!newValue, forKey: "hideCaption") } }
    static var stars: Bool { get { !d.bool(forKey: "hideStars") } set { d.set(!newValue, forKey: "hideStars") } }
    static var pauseCovered: Bool { get { !d.bool(forKey: "runCovered") } set { d.set(!newValue, forKey: "runCovered") } }
    static var welcomed: Bool { get { d.bool(forKey: "welcomed") } set { d.set(newValue, forKey: "welcomed") } }
}
