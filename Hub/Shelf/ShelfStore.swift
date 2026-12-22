import AppKit
import ExtrasCore
import QuickLookThumbnailing

/// The files on the shelf, kept after a restart.
@MainActor
final class ShelfStore: ObservableObject {
    @Published private(set) var shelf: Shelf {
        didSet { if shelf != oldValue, !Demo.isOn { UserDefaults.standard.set(try? JSONEncoder().encode(shelf), forKey: "shelf") } }
    }
    @Published private(set) var pictures: [UUID: NSImage] = [:]
    /// Files are being dragged over the panel.
    @Published var isTargeted = false
    /// Files are being dragged out of it.
    var onDragOut: (_ isDragging: Bool) -> Void = { _ in }

    init() {
        shelf = UserDefaults.standard.data(forKey: "shelf").flatMap { try? JSONDecoder().decode(Shelf.self, from: $0) } ?? Shelf()
        if Demo.isOn { shelf = Shelf(); shelf.add(Demo.shelfFiles().reversed()) }
        refresh()
    }

    func refresh() {
        var new = shelf
        new.refresh()
        if new != shelf { shelf = new }
        loadPictures()
    }

    func add(_ urls: [URL]) {
        shelf.add(urls)
        loadPictures()
    }

    func remove(_ ids: Set<UUID>) {
        shelf.remove(ids)
        for id in ids { pictures[id] = nil }
    }

    /// The file's icon right away, then a preview if there is one.
    private func loadPictures() {
        for file in shelf.files where pictures[file.id] == nil {
            pictures[file.id] = NSWorkspace.shared.icon(forFile: file.url.path)
            let request = QLThumbnailGenerator.Request(fileAt: file.url, size: CGSize(width: 96, height: 96), scale: 2, representationTypes: .thumbnail)
            Task {
                guard let preview = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request),
                      pictures[file.id] != nil else { return }
                pictures[file.id] = preview.nsImage
            }
        }
    }
}
