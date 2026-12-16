import Foundation

/// Reads the battery files the "Report Battery" shortcut saves into iCloud Drive.
public final class PhoneFileScanner: @unchecked Sendable {
    public static let defaultFolders: [URL] = {
        let base = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Mobile Documents")
        return [
            base.appendingPathComponent("iCloud~is~workflow~my~workflows/Documents/DeviceBatteries"),
            base.appendingPathComponent("com~apple~CloudDocs/DeviceBatteries"),
        ]
    }()

    private let folders: [URL]
    /// Last good reading per file path; used while a file is an iCloud placeholder or mid-write.
    private var lastGood: [String: DeviceReading] = [:]

    public init(folders: [URL] = PhoneFileScanner.defaultFolders) { self.folders = folders }

    public func scan() -> [DeviceReading] {
        let fm = FileManager.default
        var byID: [String: DeviceReading] = [:]
        var seen = Set<String>()

        func keep(_ r: DeviceReading) {
            if let e = byID[r.id], e.updatedAt >= r.updatedAt { return }
            byID[r.id] = r
        }

        for folder in folders {
            guard let names = try? fm.contentsOfDirectory(atPath: folder.path) else { continue }
            for name in names {
                if name.hasPrefix("."), name.hasSuffix(".json.icloud") {
                    let real = folder.appendingPathComponent(String(name.dropFirst().dropLast(".icloud".count)))
                    try? fm.startDownloadingUbiquitousItem(at: real)
                    seen.insert(real.path)
                    if let r = lastGood[real.path] { keep(r) }
                    continue
                }
                guard name.hasSuffix(".json"), !name.hasPrefix(".") else { continue }
                let url = folder.appendingPathComponent(name)
                seen.insert(url.path)
                let mtime = (try? fm.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) ?? Date()
                if let data = try? Data(contentsOf: url), let r = PhoneFileParser.parse(data, fileModified: mtime) {
                    lastGood[url.path] = r
                    keep(r)
                } else if let r = lastGood[url.path] {
                    keep(r)
                }
            }
        }
        lastGood = lastGood.filter { seen.contains($0.key) }
        return byID.values.sorted { $0.id < $1.id }
    }
}
