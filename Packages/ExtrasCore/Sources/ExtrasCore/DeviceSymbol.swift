/// How a speaker or microphone is connected.
public enum DeviceConnection: Sendable { case builtIn, bluetooth, display, airPlay, other }

/// The SF Symbol for a speaker or microphone. The name is the only hint at what kind of Bluetooth device it is.
public func deviceSymbol(name: String, connection: DeviceConnection, isMicrophone: Bool) -> String {
    let name = name.lowercased()
    if name.contains("airpods max") { return "airpodsmax" }
    if name.contains("airpods pro") { return "airpodspro" }
    if name.contains("airpods") { return "airpods" }
    if name.contains("beats") { return "beats.headphones" }
    if name.contains("iphone") { return "iphone" }
    if name.contains("ipad") { return "ipad" }
    if name.contains("homepod") { return "homepod.fill" }
    if name.contains("tv") || connection == .airPlay { return "tv" }
    switch connection {
    case .builtIn: return name.contains("book") ? "laptopcomputer" : "desktopcomputer"
    case .bluetooth: return "headphones"
    case .display: return "display"
    default: return isMicrophone ? "mic.fill" : "hifispeaker.fill"
    }
}
