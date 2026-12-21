import SwiftUI

extension Animation {
    /// Page changes in the panel. Attached to the transitions, not to the state change: that would also animate the
    /// panel's height, which cuts off the header on the way.
    static let panelPage = Animation.smooth(duration: 0.3)
}

extension AnyTransition {
    /// Like `.offset`, which doesn't move with an animation attached to the transition itself.
    static func slide(x: CGFloat) -> AnyTransition {
        .modifier(active: Slide(x: x), identity: Slide(x: 0))
    }
}

private struct Slide: GeometryEffect {
    var x: CGFloat
    var animatableData: CGFloat {
        get { x }
        set { x = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: x, y: 0)) }
}

/// Shows pages on top of each other while they change, but is only as tall as the current one,
/// so the panel doesn't grow to fit both during a transition.
struct PageStack: Layout {
    let current: Int

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let page = subviews.last { $0[PageNumber.self] == current } ?? subviews.last
        return page?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for page in subviews {
            page.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

private struct PageNumber: LayoutValueKey { static let defaultValue = 0 }

extension View {
    func page(_ number: Int) -> some View { layoutValue(key: PageNumber.self, value: number) }
}

/// Highlights under the mouse and more so while pressed, without fading, like items in macOS's menu bar panels.
struct PanelButtonStyle: ButtonStyle {
    enum Shape { case row, icon }
    let shape: Shape

    func makeBody(configuration: Configuration) -> some View { Highlight(shape: shape, configuration: configuration) }

    private struct Highlight: View {
        let shape: Shape
        let configuration: Configuration
        @State private var isHovering = false

        var body: some View {
            let opacity = configuration.isPressed ? 0.2 : isHovering ? 0.1 : 0
            configuration.label
                .background {
                    RoundedRectangle(cornerRadius: shape == .row ? 7 : 6)
                        .fill(.primary.opacity(opacity))
                        .padding(shape == .row ? 0 : -4)
                }
                .onHover { isHovering = $0 }
        }
    }
}
