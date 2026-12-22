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
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 10)
                    shape.fill(.primary.opacity(store.isTargeted ? 0.12 : 0.06))
                    shape.strokeBorder(.white.opacity(store.isTargeted ? 0.6 : 0))
                }
            } else {
                HStack(spacing: 8) {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(files) { file in ShelfTile(file: file, picture: store.pictures[file.id], store: store) }
                            DropMore(isTargeted: store.isTargeted)
                        }
                    }
                    .scrollIndicators(.never)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    // Cards cut off at the edge fade out, showing there's more to scroll to.
                    .mask(HStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 40) })
                    AllFiles(store: store)
                }
            }
        }
        .frame(height: 116)
        .animation(.snappy(duration: 0.25), value: files.map(\.id))
        .onAppear { store.refresh() }
    }
}

/// A file, as a card like the Displays page's.
private struct ShelfTile: View {
    static let size = CGSize(width: 104, height: 116)

    let file: Shelf.File
    let picture: NSImage?
    let store: ShelfStore
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: picture ?? NSImage()).resizable().scaledToFit().frame(width: 52, height: 52)
                .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
            Text(file.url.lastPathComponent).font(.system(size: 10.5, weight: .medium)).lineLimit(2).truncationMode(.middle)
                .multilineTextAlignment(.center).frame(height: 28, alignment: .top)
        }
        .padding(.horizontal, 8)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(isHovering ? 0.1 : 0.06)))
        .overlay { DragSource(files: [file], store: store) }
        .overlay(alignment: .top) {
            if isHovering {
                HStack {
                    if AirDrop.canSend([file.url]) {
                        CornerButton(help: "Send with AirDrop") { AirDrop.send([file.url]) } label: {
                            Image(nsImage: AirDrop.icon).resizable().frame(width: 15, height: 15)
                        }
                    }
                    Spacer()
                    CornerButton(help: "Take off the shelf") { store.remove([file.id]) } label: {
                        Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                    }
                }
                .padding(5)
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

/// A small round button in a card's corner.
private struct CornerButton<Label: View>: View {
    let help: String
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) {
            label.frame(width: 22, height: 22).background(Circle().fill(Color(white: 0.25))).contentShape(Circle())
        }
        .buttonStyle(.plain).help(help).accessibilityHidden(true)
    }
}

/// Where more files go; lights up while files are dragged over the notch.
private struct DropMore: View {
    let isTargeted: Bool

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "plus").font(.system(size: 16, weight: .medium))
            Text(isTargeted ? "Drop here" : "Drop more").font(.system(size: 10.5))
        }
        .foregroundStyle(isTargeted ? .primary : .tertiary)
        .frame(width: ShelfTile.size.width, height: ShelfTile.size.height)
        .background {
            let shape = RoundedRectangle(cornerRadius: 10)
            shape.fill(.primary.opacity(isTargeted ? 0.1 : 0))
            shape.strokeBorder(.primary.opacity(isTargeted ? 0.6 : 0.2), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        }
        .accessibilityHidden(true)
    }
}

/// Drags everything at once, sends it with AirDrop, or clears the shelf.
private struct AllFiles: View {
    @ObservedObject var store: ShelfStore

    var body: some View {
        let files = store.shelf.files, urls = files.map(\.url)
        VStack(spacing: 6) {
            if files.count > 1 {
                HStack(spacing: 6) {
                    Image(systemName: "square.stack.3d.up.fill").font(.system(size: 13))
                    Text("Drag All \(files.count)").font(.system(size: 11.5, weight: .medium))
                }
                .frame(maxWidth: .infinity).frame(height: ActionButton<EmptyView>.height)
                .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.1)))
                .overlay { DragSource(files: files, store: store) }
                .help("Drag every file out at once")
            }
            if AirDrop.canSend(urls) {
                ActionButton(title: files.count > 1 ? "AirDrop All" : "AirDrop", help: "Send with AirDrop") { AirDrop.send(urls) } icon: {
                    Image(nsImage: AirDrop.icon).resizable().frame(width: 14, height: 14)
                }
            }
            ActionButton(title: "Clear", help: "Take everything off the shelf. The files stay where they are.") {
                store.remove(Set(files.map(\.id)))
            } icon: {
                Image(systemName: "xmark.circle").font(.system(size: 12))
            }
        }
        .frame(width: 118, height: ShelfTile.size.height)
    }
}

private struct ActionButton<Icon: View>: View {
    static var height: CGFloat { 34 }
    let title: String
    let help: String
    let action: () -> Void
    @ViewBuilder let icon: Icon
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                icon
                Text(title).font(.system(size: 11.5, weight: .medium))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity).frame(height: Self.height)
            .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(isHovering ? 0.12 : 0.06)))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain).help(help)
        .onHover { isHovering = $0 }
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
