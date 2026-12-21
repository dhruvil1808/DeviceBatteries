import SwiftUI
import BatteryCore

/// A small laptop, monitor or keyboard, lit as brightly as the real one.
struct ScreenDrawing: View {
    enum Kind { case laptop, monitor, keyboard }
    let kind: Kind
    let level: Double

    private var light: Double { 0.15 + 0.85 * level }   // never so dark that it can't be seen

    var body: some View {
        switch kind {
        case .laptop: LaptopShape { screen }
        case .monitor:
            VStack(spacing: 0) {
                screen.aspectRatio(1.78, contentMode: .fit)
                Rectangle().fill(Color(white: 0.48)).frame(width: 12, height: 6)
                Capsule().fill(Color(white: 0.62)).frame(width: 34, height: 3)
            }
            .fixedSize(horizontal: true, vertical: false)
        case .keyboard:
            KeyboardShape { _ in .white.opacity(light) }.shadow(color: .white.opacity(0.35 * level), radius: 7)
        }
    }

    private var screen: some View {
        let shape = RoundedRectangle(cornerRadius: 4)
        let colors = [Color(red: 0.42, green: 0.72, blue: 1), Color(red: 0.62, green: 0.5, blue: 0.95), Color(red: 1, green: 0.62, blue: 0.55)]
        return shape.fill(.black)
            .overlay { LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing).opacity(light).clipShape(shape) }
            .overlay { shape.strokeBorder(Color(white: 0.3), lineWidth: 2) }
            .shadow(color: colors[1].opacity(0.55 * level), radius: 8)
    }
}

/// A device that's filled up to its battery level, in the level's color. Drawn 54 points high.
struct DeviceDrawing: View {
    let item: DisplayItem
    static let height: CGFloat = 54

    private var color: Color { LevelBand(level: item.level, isLowPower: item.reading.isLowPower == true).color }

    var body: some View {
        drawing.frame(height: Self.height).accessibilityHidden(true)
    }

    @ViewBuilder private var drawing: some View {
        if item.symbol.contains("chargingcase") {
            filled(RoundedRectangle(cornerRadius: 14)).frame(width: 54, height: 42)
                .overlay(alignment: .top) { Rectangle().fill(.black.opacity(0.45)).frame(height: 1.5).padding(.horizontal, 2).offset(y: 14) }
                .overlay { Circle().fill(.white.opacity(0.8)).frame(width: 3, height: 3) }
        } else {
            switch item.reading.kind {
            case .mac: LaptopShape { filled(RoundedRectangle(cornerRadius: 4)) }
            case .iphone:
                filled(RoundedRectangle(cornerRadius: 7)).frame(width: 28)
                    .overlay(alignment: .top) { Capsule().fill(.black).frame(width: 9, height: 3).offset(y: 5) }
            case .ipad: filled(RoundedRectangle(cornerRadius: 6)).frame(width: 41)
            case .watch:
                VStack(spacing: -2) {
                    strap(top: 5, bottom: 1)
                    filled(RoundedRectangle(cornerRadius: 9)).frame(width: 30, height: 35).zIndex(1)
                        .overlay(alignment: .trailing) { Capsule().fill(Color(white: 0.55)).frame(width: 3, height: 8).offset(x: 2.5, y: -4) }
                    strap(top: 1, bottom: 5)
                }
            case .pencil:
                VStack(spacing: 0) {
                    filled(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4)).frame(width: 10, height: 50)
                    Tip().fill(Color(white: 0.75)).frame(width: 9, height: 9)
                }
                .rotationEffect(.degrees(38))
                .frame(width: 44)
            case .keyboard:
                let lit = Double(item.level) / 100
                KeyboardShape { $0 < lit ? color : .white.opacity(0.16) }
            case .airpods:
                if let earbuds = item.earbuds {
                    HStack(spacing: 5) { bud("airpodpro.left", earbuds.left); bud("airpodpro.right", earbuds.right) }
                } else {
                    symbol(item.symbol, item.level, color)
                }
            case .mouse: symbol("computermouse.fill", item.level, color)
            case .other: symbol("circle.fill", item.level, color)
            case .headphones: symbol(item.symbol, item.level, color)
            }
        }
    }

    /// A dark screen with the level in it.
    private func filled(_ shape: some InsettableShape) -> some View {
        shape.fill(Color(white: 0.13))
            .overlay { LevelFill(level: item.level).fill(color.gradient).clipShape(shape) }
            .overlay { shape.strokeBorder(Color(white: 0.42), lineWidth: 2) }
            .shadow(color: color.opacity(0.35), radius: 6)
    }

    private func bud(_ name: String, _ level: Int) -> some View {
        symbol(name, level, LevelBand(level: level, isLowPower: false).color)
    }

    private func symbol(_ name: String, _ level: Int, _ color: Color) -> some View {
        let image = Image(systemName: name).font(.system(size: 42, weight: .regular))
        return image.foregroundStyle(.primary.opacity(0.22))
            .overlay { image.foregroundStyle(color.gradient).mask { LevelFill(level: level) } }
            .shadow(color: color.opacity(0.35), radius: 6)
    }

    private func strap(top: CGFloat, bottom: CGFloat) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top)
            .fill(Color(white: 0.32)).frame(width: 20, height: 11)
    }
}

/// The lower part of its space, as high as the level. Never so low that it's hidden by the rim.
private struct LevelFill: Shape {
    let level: Int
    func path(in rect: CGRect) -> Path {
        let height = rect.height * CGFloat(min(max(level, 14), 100)) / 100
        return Path(CGRect(x: rect.minX, y: rect.maxY - height, width: rect.width, height: height))
    }
}

private struct Tip: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

private struct LaptopShape<Screen: View>: View {
    @ViewBuilder let screen: Screen
    var body: some View {
        VStack(spacing: 0) {
            screen.aspectRatio(1.55, contentMode: .fit).padding(.horizontal, 7)
            UnevenRoundedRectangle(topLeadingRadius: 1, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: 1)
                .fill(Color(white: 0.62)).frame(height: 5)
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

private struct KeyboardShape: View {
    /// By how far to the right a key is, from 0 to 1.
    let color: (Double) -> Color

    var body: some View {
        VStack(spacing: 3) {
            ForEach(0..<3) { _ in HStack(spacing: 3) { ForEach(0..<9) { key(width: 7, at: Double($0) / 9) } } }
            HStack(spacing: 3) {
                key(width: 7, at: 0); key(width: 7, at: 1.0 / 9); key(width: 47, at: 2.0 / 9); key(width: 7, at: 7.0 / 9); key(width: 7, at: 8.0 / 9)
            }
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 5).fill(Color(white: 0.2)))
    }

    private func key(width: CGFloat, at place: Double) -> some View {
        RoundedRectangle(cornerRadius: 1.5).fill(color(place)).frame(width: width, height: 7)
    }
}
