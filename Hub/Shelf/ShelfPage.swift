import ExtrasCore
import SwiftUI

/// Files to drag out again: the notch's Shelf page, and a part of Home.
struct ShelfPage: View {
    @ObservedObject var store: ShelfStore
    private var files: [Shelf.File] { store.shelf.files }

    var body: some View {
        Group {
            if files.isEmpty {
                VStack(spacing: 14) {
                    HStack(alignment: .bottom, spacing: 16) {
                        ForEach([38.0, 48, 30, 44], id: \.self) { height in
                            RoundedRectangle(cornerRadius: 5).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])).frame(width: 36, height: height)
                        }
                    }
                    .opacity(store.isTargeted ? 1 : 0.4)
                    Text(store.isTargeted ? "Drop to keep here" : "Drag files onto the notch to keep them here").font(.system(size: 12))
                }
                .foregroundStyle(store.isTargeted ? .primary : .secondary)
                .padding(.top, ShelfTile.top + ShelfTile.picture - 48)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                HStack(alignment: .top, spacing: 0) {
                    ScrollView(.horizontal) {
                        HStack(alignment: .top, spacing: 2) {
                            ForEach(files) { file in ShelfTile(file: file, picture: store.pictures[file.id], store: store) }
                        }
                        .padding(.horizontal, 8)
                    }
                    .scrollIndicators(.automatic)
                    if files.count > 1 { AllFiles(store: store).padding(.trailing, 14).padding(.top, 12) }
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .frame(height: 116)
        .background(alignment: .top) { Board().padding(.horizontal, 10).padding(.top, ShelfTile.top + ShelfTile.picture) }
        .background {
            let shape = RoundedRectangle(cornerRadius: 10)
            shape.fill(.white.opacity(store.isTargeted ? 0.12 : 0.05))
            shape.strokeBorder(.white.opacity(store.isTargeted ? 0.6 : 0))
        }
        .onAppear { store.refresh() }
    }
}

/// Sends files with AirDrop: macOS shows its own window to pick a nearby device.
@MainActor
enum AirDrop {
    private static var service: NSSharingService? { NSSharingService(named: .sendViaAirDrop) }
    static var icon: NSImage { service?.image ?? NSImage(systemSymbolName: "dot.radiowaves.left.and.right", accessibilityDescription: nil) ?? NSImage() }

    static func canSend(_ urls: [URL]) -> Bool { service?.canPerform(withItems: urls) == true }

    static func send(_ urls: [URL]) {
        guard let service, service.canPerform(withItems: urls) else { return }
        // In front of the panel, which stays open behind it.
        NSApp.activate()
        service.perform(withItems: urls)
    }
}

/// What the files stand on.
private struct Board: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 2).fill(LinearGradient(colors: [Color(white: 0.55), Color(white: 0.3)], startPoint: .top, endPoint: .bottom))
            .frame(height: 5).shadow(color: .black, radius: 5, y: 4)
    }
}

private struct ShelfTile: View {
    static let top: CGFloat = 10
    static let picture: CGFloat = 54

    let file: Shelf.File
    let picture: NSImage?
    let store: ShelfStore
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: picture ?? NSImage()).resizable().scaledToFit().frame(width: Self.picture, height: Self.picture, alignment: .bottom)
                .shadow(color: .black.opacity(0.5), radius: 3, x: 1)
            Text(file.url.lastPathComponent).font(.system(size: 10)).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.center)
                .frame(height: 26, alignment: .top)
        }
        .frame(width: 80)
        .padding(.top, Self.top)
        .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(isHovering ? 0.08 : 0)).padding(.vertical, 2))
        .overlay { DragSource(files: [file], store: store) }
        .overlay(alignment: .topLeading) {
            if isHovering, AirDrop.canSend([file.url]) {
                Button { AirDrop.send([file.url]) } label: {
                    Image(nsImage: AirDrop.icon).resizable().frame(width: 16, height: 16).padding(3).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help("Send with AirDrop").accessibilityHidden(true)
            }
        }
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
        .accessibilityAction(named: "Send with AirDrop") { AirDrop.send([file.url]) }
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
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.2)))
            .overlay { DragSource(files: store.shelf.files, store: store) }
            HStack(spacing: 8) {
                let urls = store.shelf.files.map(\.url)
                if AirDrop.canSend(urls) {
                    Button { AirDrop.send(urls) } label: { Image(nsImage: AirDrop.icon).resizable().frame(width: 16, height: 16) }
                        .buttonStyle(.borderless).help("Send all with AirDrop").accessibilityLabel("Send all with AirDrop")
                }
                Button("Clear") { store.remove(Set(store.shelf.files.map(\.id))) }
                    .font(.system(size: 11)).buttonStyle(.borderless).help("Take everything off the shelf. The files stay where they are.")
            }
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
