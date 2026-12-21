import CoreGraphics

public enum Direction: Sendable { case left, right, up, down }

public enum SnapPosition: CaseIterable, Sendable {
    case left, right, full, topLeft, topRight, bottomLeft, bottomRight

    /// Within a screen's usable area, with y growing downwards.
    public func frame(in area: CGRect) -> CGRect {
        let w = (area.width / 2).rounded(.down), h = (area.height / 2).rounded(.down)
        let right = area.minX + w, bottom = area.minY + h
        let restW = area.width - w, restH = area.height - h
        return switch self {
        case .full: area
        case .left: CGRect(x: area.minX, y: area.minY, width: w, height: area.height)
        case .right: CGRect(x: right, y: area.minY, width: restW, height: area.height)
        case .topLeft: CGRect(x: area.minX, y: area.minY, width: w, height: h)
        case .topRight: CGRect(x: right, y: area.minY, width: restW, height: h)
        case .bottomLeft: CGRect(x: area.minX, y: bottom, width: w, height: restH)
        case .bottomRight: CGRect(x: right, y: bottom, width: restW, height: restH)
        }
    }

    /// The position a window is in, allowing for apps that only resize in steps.
    public static func current(_ frame: CGRect, in area: CGRect, tolerance: CGFloat = 12) -> SnapPosition? {
        allCases.first {
            let f = $0.frame(in: area)
            return abs(f.minX - frame.minX) <= tolerance && abs(f.minY - frame.minY) <= tolerance
                && abs(f.maxX - frame.maxX) <= tolerance && abs(f.maxY - frame.maxY) <= tolerance
        }
    }
}

public enum SnapResult: Equatable, Sendable { case move(SnapPosition), restore, minimize }

/// Follows Windows: up from a half gives a quarter, down from full screen restores, down again minimizes.
public func snap(from position: SnapPosition?, _ direction: Direction) -> SnapResult {
    switch (direction, position) {
    case (.left, .topRight): .move(.topLeft)
    case (.left, .bottomRight): .move(.bottomLeft)
    case (.left, _): .move(.left)
    case (.right, .topLeft): .move(.topRight)
    case (.right, .bottomLeft): .move(.bottomRight)
    case (.right, _): .move(.right)
    case (.up, .left): .move(.topLeft)
    case (.up, .right): .move(.topRight)
    case (.up, .bottomLeft): .move(.left)
    case (.up, .bottomRight): .move(.right)
    case (.up, _): .move(.full)
    case (.down, .left): .move(.bottomLeft)
    case (.down, .right): .move(.bottomRight)
    case (.down, .topLeft): .move(.left)
    case (.down, .topRight): .move(.right)
    case (.down, .full): .restore
    case (.down, _): .minimize
    }
}
