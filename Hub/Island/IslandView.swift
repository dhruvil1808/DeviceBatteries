import SwiftUI

@MainActor
final class IslandModel: ObservableObject {
    @Published var isOpen = false
    /// The notch, or a small tab on screens without one.
    @Published var closedSize = CGSize(width: 180, height: 32)
    /// Down to the bottom of the menu bar, so a click just under the notch counts too.
    @Published var clickHeight: CGFloat = 32
    var toggle: () -> Void = {}
}

/// Black like the notch: grows a little under the mouse, and into the panel when clicked.
struct IslandView: View {
    static let openWidth = NotchPanel.width

    @ObservedObject var model: IslandModel
    let panel: AnyView
    @State private var isHovering = false
    @State private var panelHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var size: CGSize {
        if model.isOpen { return CGSize(width: Self.openWidth, height: max(panelHeight, model.clickHeight)) }
        let grow: CGFloat = isHovering ? 1 : 0
        return CGSize(width: model.closedSize.width + 12 * grow, height: model.closedSize.height + 8 * grow)
    }

    private var shape: IslandShape {
        model.isOpen ? IslandShape(flare: 10, radius: 24) : isHovering ? IslandShape(flare: 6, radius: 13) : IslandShape(flare: 0, radius: 9)
    }

    var body: some View {
        shape.fill(.black)
            .overlay(alignment: .top) {
                ZStack(alignment: .top) {
                    if model.isOpen {
                        panel
                            .fixedSize(horizontal: false, vertical: true)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                                withAnimation(reduceMotion ? nil : .panelPage) { panelHeight = height }
                            }
                            .transition(.opacity)
                    }
                }
                .frame(width: Self.openWidth)
            }
            .frame(width: size.width, height: size.height)
            .clipShape(shape)
            .overlay(alignment: .top) { clickArea }
            // The window changes under the mouse, so macOS may not say that it left. The island would close in two steps.
            .onChange(of: model.isOpen) { isHovering = false }
            .animation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.18), value: model.isOpen)
            .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.3), value: isHovering)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            .environment(\.colorScheme, .dark)
    }

    /// The notch itself: opens the panel, and closes it again.
    private var clickArea: some View {
        Color.black.opacity(0.01)   // fully clear parts let clicks through
            // Beside the notch are the panel's buttons.
            .frame(width: model.isOpen ? model.closedSize.width : size.width, height: model.isOpen ? model.closedSize.height : max(size.height, model.clickHeight))
            .contentShape(Rectangle())
            .onHover { isHovering = $0 && !model.isOpen }
            .onTapGesture { model.toggle() }
            .accessibilityElement()
            .accessibilityLabel("MacExtras")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.toggle() }
    }
}

/// Flat along the top edge of the screen, with corners that flare out into it and round ones at the bottom.
struct IslandShape: Shape {
    var flare: CGFloat
    var radius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(flare, radius) }
        set { flare = newValue.first; radius = newValue.second }
    }

    /// The flares are outside of `rect`, so the panel keeps its full width.
    func path(in rect: CGRect) -> Path {
        let flare = max(flare, 0), radius = max(min(radius, rect.height / 2, rect.width / 2), 0)
        return Path { path in
            path.move(to: CGPoint(x: rect.minX - flare, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY + flare), control: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - radius))
            path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX + radius, y: rect.maxY), radius: radius)
            path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY - radius), radius: radius)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + flare))
            path.addQuadCurve(to: CGPoint(x: rect.maxX + flare, y: rect.minY), control: CGPoint(x: rect.maxX, y: rect.minY))
            path.closeSubpath()
        }
    }
}
