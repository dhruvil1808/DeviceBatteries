import Foundation

/// Finds the apps using the most energy from `top -stats pid,power`.
public enum EnergyUse {
    /// Our own cut-off, on the scale of Activity Monitor's Energy Impact. Apple doesn't publish the one it uses.
    static let significant = 20.0

    /// Power per process id in the last sample; the first one has no interval to measure over.
    public static func parse(top output: String) -> [Int32: Double] {
        var result: [Int32: Double] = [:]
        for line in output.split(separator: "\n") {
            let columns = line.split(separator: " ")
            guard columns.count == 2 else { continue }
            if columns[0] == "PID" { result = [:]; continue }
            // top can mark a process id with a trailing sign.
            if let pid = Int32(columns[0].prefix { $0.isNumber }), let power = Double(columns[1]) { result[pid] = power }
        }
        return result
    }

    /// Bundle paths of the apps using significant energy, heaviest first. Helpers count towards the app they're inside.
    public static func heavyApps(_ power: [Int32: Double], path: (Int32) -> String?) -> [String] {
        var apps: [String: Double] = [:]
        for (pid, value) in power where value > 0 {
            guard let path = path(pid), let end = path.range(of: ".app/") else { continue }
            apps[String(path[..<end.lowerBound]) + ".app", default: 0] += value
        }
        return apps.filter { $0.value >= significant }.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map(\.key)
    }
}
