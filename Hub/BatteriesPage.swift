import SwiftUI
import BatteryCore

/// The Batteries page: a card for every device in the user's order, with a drawing that's filled up to its level.
/// Names are shown whole, on up to two lines; Home shortens them.
struct BatteriesPage: View {
    let state: PanelState
    /// The cards can be dragged; the others make room.
    let isReordering: Bool
    @Environment(\.isWide) private var isWide
    @State private var draggedID: String?
    @State private var distance = CGSize.zero

    private var height: CGFloat { isWide ? 128 : 98 }
    private static let spacing: CGFloat = 6

    private var items: [DisplayItem] { state.items }
    private var columns: Int {
        guard isWide else { return min(items.count, 2) }
        return items.count == 5 || items.count == 6 ? 3 : min(items.count, 4)   // no lonely card on a second row
    }
    private var width: CGFloat {
        let room: CGFloat = isWide ? NotchPanel.width - 28 : 300
        return min((room - Self.spacing * CGFloat(columns - 1)) / CGFloat(columns), isWide ? 200 : room)
    }
    private var from: Int? { items.firstIndex { $0.id == draggedID } }
    private var target: Int? {
        from.map {
            DisplayOrder.dropIndex(from: $0, x: distance.width / (width + Self.spacing), y: distance.height / (height + Self.spacing),
                                   columns: columns, count: items.count)
        }
    }

    var body: some View {
        if items.isEmpty {
            Text("No batteries found yet").font(.system(size: 12)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).padding(.vertical, 24)
        } else {
            VStack(spacing: 8) {
                if items.count > 12 { ScrollView { cards }.frame(height: (height + Self.spacing) * (isWide ? 2.5 : 5.5)) } else { cards }
                if isReordering {
                    Text("\(isWide ? "" : "Drag to change the order. ")Widgets show the first \(WidgetCapacity.medium) or \(WidgetCapacity.large).")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var cards: some View {
        let rows = (items.count + columns - 1) / columns
        return ZStack(alignment: .topLeading) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let isDragged = item.id == draggedID
                let place = position(isDragged ? index : slot(index))
                let isMac = item.reading.kind == .mac
                BatteryCard(item: item, name: item.title, now: state.now, timeLeft: isMac ? state.timeLeft : nil, health: isMac ? state.macHealth : nil,
                            isMovable: isReordering, isDragged: isDragged)
                    .frame(width: width, height: height)
                    .contentShape(Rectangle())
                    .gesture(drag(item), isEnabled: isReordering)
                    .offset(x: place.x + (isDragged ? distance.width : 0), y: place.y + (isDragged ? distance.height : 0))
                    .animation(isDragged || draggedID == nil ? nil : .easeOut(duration: 0.15), value: target)
                    .zIndex(isDragged ? 1 : 0)
                    .accessibilityElement(children: .combine)
                    .accessibilityAction(named: "Move earlier") { state.onMove(item.id, index - 1) }
                    .accessibilityAction(named: "Move later") { state.onMove(item.id, index + 1) }
            }
        }
        .frame(width: CGFloat(columns) * (width + Self.spacing) - Self.spacing,
               height: CGFloat(rows) * (height + Self.spacing) - Self.spacing, alignment: .topLeading)
    }

    private func position(_ slot: Int) -> CGPoint {
        CGPoint(x: CGFloat(slot % columns) * (width + Self.spacing), y: CGFloat(slot / columns) * (height + Self.spacing))
    }

    /// Where a card goes to make room for the dragged one.
    private func slot(_ index: Int) -> Int {
        guard let from, let target else { return index }
        if from < index, index <= target { return index - 1 }
        if target <= index, index < from { return index + 1 }
        return index
    }

    private func drag(_ item: DisplayItem) -> some Gesture {
        // Global: the card itself moves, so distances in its own space would jitter.
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged { draggedID = item.id; distance = $0.translation }
            .onEnded { _ in
                if let from, let target, from != target { state.onMove(item.id, target) }
                draggedID = nil
                distance = .zero
            }
    }
}

private struct BatteryCard: View {
    let item: DisplayItem
    let name: String
    let now: Date
    let timeLeft: String?
    let health: BatteryHealth?
    let isMovable: Bool
    let isDragged: Bool
    @Environment(\.isWide) private var isWide

    private var isAlert: Bool { needsCharging(item, now: now) }

    /// The time left says more than "Charging", which the bolt shows too.
    private var status: String? {
        let status = statusText(item, now: now, isAlert: isAlert)
        guard let timeLeft else { return status }
        return status == nil || status == "Charging" ? timeLeft : status
    }

    var body: some View {
        let color = LevelBand(level: item.level, isLowPower: item.reading.isLowPower == true).color
        let shape = RoundedRectangle(cornerRadius: 10)
        let level = Text("\(item.level)%").font(.system(size: 15, weight: .semibold)).monospacedDigit()
            .foregroundStyle(isAlert ? AnyShapeStyle(color) : AnyShapeStyle(.primary))
        let bolt = Image(systemName: "bolt.fill").font(.system(size: 12)).foregroundStyle(color).opacity(item.isCharging == true ? 1 : 0)
        let status = Text(status ?? " ").font(.system(size: 10)).foregroundStyle(.secondary).minimumScaleFactor(0.85)
        let name = Text(name).font(.system(size: 12, weight: .medium)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        let healthLine = health.map {
            Text($0.text).font(.system(size: 10)).foregroundStyle($0.needsService ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
        }
        Group {
            if isWide {
                VStack(alignment: .leading, spacing: 0) {
                    // The level beside the drawing, so the name below has the whole width.
                    HStack(alignment: .top, spacing: 4) {
                        // A little smaller, so a laptop and its level fit; it never widens the card.
                        DeviceDrawing(item: item).scaleEffect(0.85).frame(minWidth: 0, maxWidth: .infinity)
                        HStack(spacing: 2) { bolt; level.fixedSize() }
                    }
                    Spacer(minLength: 0)
                    name
                    status
                    healthLine
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        DeviceDrawing(item: item).scaleEffect(0.72, anchor: .leading).frame(width: 66, height: 40, alignment: .leading)
                        Spacer(minLength: 0)
                        bolt
                        level.fixedSize()
                    }
                    Spacer(minLength: 0)
                    name
                    status
                    healthLine
                }
            }
        }
        .lineLimit(1)   // the name allows two
        .padding(.horizontal, 10).padding(.top, 9).padding(.bottom, 8)
        .background(isAlert ? AnyShapeStyle(color.opacity(0.14)) : AnyShapeStyle(.clear))
        .background(isDragged ? AnyShapeStyle(.background) : AnyShapeStyle(.clear))   // so the others don't show through
        .background(.primary.opacity(0.06))
        .clipShape(shape)
        .overlay { if isMovable { shape.strokeBorder(.primary.opacity(isDragged ? 0.6 : 0.25)) } }
        .shadow(color: .black.opacity(isDragged ? 0.4 : 0), radius: 5, y: 2)
        .opacity(isStale(item.reading, now: now) ? 0.45 : 1)
        .help([item.title, statusText(item, now: now, isAlert: isAlert), timeLeft, health?.text].compactMap { $0 }.joined(separator: "\n"))
    }
}
