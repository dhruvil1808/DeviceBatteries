import ExtrasCore
import SwiftUI

/// The notch's Shelf page: files to drag out again.
struct ShelfPage: View {
    @ObservedObject var store: ShelfStore
    private var files: [Shelf.File] { store.shelf.files }

    var body: some View {
        Group {
            if files.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "tray.and.arrow.down").font(.system(size: 20))
                    Text(store.isTargeted ? "Drop to keep here" : "Drag files onto the notch to keep them here").font(.system(size: 12))
                }
                .foregroundStyle(store.isTargeted ? .primary : .secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 0) {
                    ScrollView(.horizontal) {
                        HStack(alignment: .top, spacing: 2) {
                            ForEach(files) { file in ShelfTile(file: file, picture: store.pictures[file.id], store: store) }
                        }
                        .padding(.horizontal, 8)
                    }
                    .scrollIndicators(.automatic)
                    if files.count > 1 { AllFiles(store: store).padding(.trailing, 8) }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(height: 104)
        .background {
            let shape = RoundedRectangle(cornerRadius: 10)
            shape.fill(.white.opacity(store.isTargeted ? 0.12 : 0.05))
            shape.strokeBorder(.white.opacity(store.isTargeted ? 0.6 : files.isEmpty ? 0.2 : 0), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
        .padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 16)
        .onAppear { store.refresh() }
    }
}

private struct ShelfTile: View {
    let file: Shelf.File
    let picture: NSImage?
    let store: ShelfStore
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 4) {
            Image(nsImage: picture ?? NSImage()).resizable().scaledToFit().frame(width: 48, height: 48)
            Text(file.url.lastPathComponent).font(.system(size: 10)).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.center)
                .frame(height: 26, alignment: .top)
        }
        .frame(width: 76)
        .padding(.top, 8)
        .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(isHovering ? 0.08 : 0)).padding(.vertical, 2))
        .overlay { DragSource(files: [file], store: store) }
        .overlay(alignment: .topTrailing) {
            if isHovering {
                Button { store.remove([file.id]) } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 14)).symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Color(white: 0.35)).padding(4).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help("Take off the shelf").accessibilityHidden(true)
            }
        }
        .onHover { isHovering = $0 }
        .help("\(file.url.lastPathComponent)\nDrag it out, or double-click to open it")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(file.url.lastPathComponent)
        .accessibilityAction(named: "Open") { NSWorkspace.shared.open(file.url) }
        .accessibilityAction(named: "Take off the shelf") { store.remove([file.id]) }
    }
}

/// Drags everything at once, or clears the shelf.
private struct AllFiles: View {
    @ObservedObject var store: ShelfStore

    var body: some View {
        VStack(spacing: 6) {
            VStack(spacing: 3) {
                Image(systemName: "square.stack.3d.up.fill").font(.system(size: 18))
                Text("Drag All \(store.shelf.files.count)").font(.system(size: 10.5, weight: .medium))
            }
            .frame(width: 74, height: 54)
            .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.1)))
            .overlay { DragSource(files: store.shelf.files, store: store) }
            Button("Clear") { store.remove(Set(store.shelf.files.map(\.id))) }
                .font(.system(size: 11)).buttonStyle(.borderless).help("Take everything off the shelf. The files stay where they are.")
        }
    }
}

/// Starts a drag of files. SwiftUI's own can't drag several, or say whether they were dropped somewhere.
private struct DragSource: NSViewRepresentable {
    let files: [Shelf.File]
    let store: ShelfStore

    func makeNSView(context: Context) -> DragSourceView { DragSourceView() }
    func updateNSView(_ view: DragSourceView, context: Context) {
        view.files = files
        view.store = store
    }
}

private final class DragSourceView: NSView, NSDraggingSource {
    var files: [Shelf.File] = []
    weak var store: ShelfStore?
    private var pressedAt: NSPoint?
    /// What's being dragged, even if the shelf changes meanwhile.
    private var dragged: Set<UUID> = []

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        pressedAt = event.locationInWindow
        if event.clickCount == 2, files.count == 1 { NSWorkspace.shared.open(files[0].url) }
    }
    override func mouseUp(with event: NSEvent) { pressedAt = nil }

    override func mouseDragged(with event: NSEvent) {
        guard let start = pressedAt, hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) > 3, let store else { return }
        pressedAt = nil
        dragged = Set(files.map(\.id))
        let items = files.enumerated().map { index, file in
            let item = NSDraggingItem(pasteboardWriter: file.url as NSURL)
            let offset = CGFloat(min(index, 4)) * 5
            item.setDraggingFrame(NSRect(x: bounds.midX - 24 + offset, y: bounds.midY - 24 - offset, width: 48, height: 48),
                                  contents: store.pictures[file.id])
            return item
        }
        store.onDragOut(true)
        beginDraggingSession(with: items, event: event, source: self)
    }

    /// The same choices as when dragging from Finder: whoever receives the files decides.
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .move, .link, .generic] : []
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        store?.onDragOut(false)
        // Dropped somewhere, so it's no longer needed here.
        if !operation.isEmpty { store?.remove(dragged) }
        dragged = []
    }
}
