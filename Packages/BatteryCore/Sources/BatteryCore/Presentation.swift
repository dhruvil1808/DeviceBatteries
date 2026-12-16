/// Colour band for a battery level: green > 20, yellow 11–20, red ≤ 10.
public enum LevelBand: Sendable {
    case good, low, critical
    public init(level: Int) {
        switch level {
        case ...10: self = .critical
        case ...20: self = .low
        default: self = .good
        }
    }
}

public extension DeviceKind {
    var symbolName: String {
        switch self {
        case .mac: "laptopcomputer"
        case .iphone: "iphone"
        case .ipad: "ipad"
        case .watch: "applewatch"
        case .airpods: "airpodspro"
        case .headphones: "headphones"
        case .keyboard: "keyboard"
        case .mouse: "computermouse"
        case .other: "circle"
        }
    }
}
