import Foundation

/// Turns this Mac's Low Power Mode on or off, on battery and on the power adapter.
/// macOS only lets an administrator do that, so it shows its own approval window; this app never sees the password.
enum LowPowerSwitch {
    static func set(_ on: Bool) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", """
            do shell script "/usr/bin/pmset -a lowpowermode \(on ? 1 : 0)" \
            with prompt "Batteries Hub wants to turn Low Power Mode \(on ? "on" : "off")." with administrator privileges
            """]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()   // Cancelled: nothing changes, and the switch keeps showing the real state.
    }
}
