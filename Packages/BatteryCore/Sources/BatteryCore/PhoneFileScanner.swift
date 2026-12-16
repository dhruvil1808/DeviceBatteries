import Foundation

public struct ScanResult: Equatable, Sendable {
    public var readings: [DeviceReading]
    /// Devices whose file exists but couldn't be read now (iCloud placeholder, mid-write, corrupt)
    /// and have no in-memory last good reading — callers keep their stored row.
    public var pendingIDs: Set<String>
}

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

    public func scan() -> ScanResult {
        let fm = FileManager.default
        var byID: [String: DeviceReading] = [:]
        var seen = Set<String>()
        var pending = Set<String>()
        func idFor(_ url: URL) -> String { "file:" + url.deletingPathExtension().lastPathComponent.lowercased() }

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
                    if let r = lastGood[real.path] { keep(r) } else { pending.insert(idFor(real)) }
                    continue
                }
                guard name.hasSuffix(".json"), !name.hasPrefix(".") else { continue }
                let url = folder.appendingPathComponent(name)
                seen.insert(url.path)
                // File Provider (macOS 14+) keeps evicted files under their real name: don't block on them.
                let values = try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey, .contentModificationDateKey])
                if let status = values?.ubiquitousItemDownloadingStatus, status != .current {
                    try? fm.startDownloadingUbiquitousItem(at: url)
                    if let r = lastGood[url.path] { keep(r) } else { pending.insert(idFor(url)) }
                    continue
                }
                let mtime = values?.contentModificationDate ?? Date()
                if let data = coordinatedRead(url), let r = PhoneFileParser.parse(data, fileModified: mtime) {
                    lastGood[url.path] = r
                    keep(r)
                } else if let r = lastGood[url.path] {
                    keep(r)
                } else {
                    pending.insert(idFor(url))
                }
            }
        }
        lastGood = lastGood.filter { seen.contains($0.key) }
        return ScanResult(readings: byID.values.sorted { $0.id < $1.id },
                          pendingIDs: pending.subtracting(byID.keys))
    }

    /// Reads through NSFileCoordinator so a file iCloud is replacing isn't read half-written.
    private func coordinatedRead(_ url: URL) -> Data? {
        var data: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &err) { data = try? Data(contentsOf: $0) }
        return data
    }
}
