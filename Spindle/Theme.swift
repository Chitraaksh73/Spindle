import SwiftUI
import UIKit

let podAccent = Color(red: 0.184, green: 0.482, blue: 0.878)   // classic iPod selection blue

// MARK: - Body finishes

enum GradientStyle: String, CaseIterable {
    case solid, vertical, horizontal, diagonal, radial

    var title: String {
        switch self {
        case .solid: return "Solid"
        case .vertical: return "Vertical"
        case .horizontal: return "Horizontal"
        case .diagonal: return "Diagonal"
        case .radial: return "Radial"
        }
    }

    var next: GradientStyle {
        let all = GradientStyle.allCases
        let i = all.firstIndex(of: self) ?? 0
        return all[(i + 1) % all.count]
    }
}

struct BodyFinish: Equatable {
    var name: String
    var style: GradientStyle
    var c1: String
    var c2: String

    static let presets: [BodyFinish] = [
        BodyFinish(name: "Black", style: .solid, c1: "#000000", c2: "#000000"),
        BodyFinish(name: "Graphite", style: .vertical, c1: "#4a4a4f", c2: "#26262a"),
        BodyFinish(name: "Silver", style: .vertical, c1: "#f4f4f6", c2: "#c4c5ca"),
        BodyFinish(name: "Pearl", style: .radial, c1: "#ffffff", c2: "#d8d4cc"),
        BodyFinish(name: "Midnight", style: .vertical, c1: "#2e4178", c2: "#111a3c"),
        BodyFinish(name: "Twilight", style: .diagonal, c1: "#5e4d9e", c2: "#1d1842"),
        BodyFinish(name: "Ocean", style: .vertical, c1: "#1f7090", c2: "#0b2e44"),
        BodyFinish(name: "Bordeaux", style: .diagonal, c1: "#8a2440", c2: "#3a0b1a"),
        BodyFinish(name: "Champagne", style: .vertical, c1: "#ecdcbc", c2: "#b8975f"),
        BodyFinish(name: "Rosé", style: .diagonal, c1: "#f4cdd3", c2: "#c27f93"),
        BodyFinish(name: "Gold Leaf", style: .diagonal, c1: "#ecce82", c2: "#9a6f2a")
    ]

    /// Mid-tone of the finish, used to tint the wheel.
    var average: (Double, Double, Double) {
        let a = HexColor.rgb(c1)
        let b = style == .solid ? a : HexColor.rgb(c2)
        return ((a.0 + b.0) / 2, (a.1 + b.1) / 2, (a.2 + b.2) / 2)
    }

    var isLight: Bool {
        let a = HexColor.luminance(c1)
        let b = style == .solid ? a : HexColor.luminance(c2)
        return (a + b) / 2 > 0.5
    }
}

enum HexColor {
    static func rgb(_ hex: String) -> (Double, Double, Double) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let n = UInt32(s, radix: 16) else { return (0, 0, 0) }
        return (Double((n >> 16) & 0xFF) / 255, Double((n >> 8) & 0xFF) / 255, Double(n & 0xFF) / 255)
    }

    static func luminance(_ hex: String) -> Double {
        let c = rgb(hex)
        return 0.2126 * c.0 + 0.7152 * c.1 + 0.0722 * c.2
    }

    static func color(_ hex: String) -> Color {
        let c = rgb(hex)
        return Color(red: c.0, green: c.1, blue: c.2)
    }

    static func uiColor(_ hex: String) -> UIColor {
        let c = rgb(hex)
        return UIColor(red: CGFloat(c.0), green: CGFloat(c.1), blue: CGFloat(c.2), alpha: 1)
    }

    static func hex(_ color: UIColor) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> Int { Int((max(0, min(1, v)) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", byte(r), byte(g), byte(b))
    }
}

/// One fixed view whose colours change (same approach as the wheel, which updates live).
struct FinishBackground: View {
    let finish: BodyFinish

    var body: some View {
        let a = HexColor.color(finish.c1)
        let b = finish.style == .solid ? a : HexColor.color(finish.c2)
        let ends = FinishBackground.endpoints(finish.style)
        ZStack {
            Rectangle()
                .fill(LinearGradient(colors: [a, b], startPoint: ends.0, endPoint: ends.1))
            Rectangle()
                .fill(EllipticalGradient(colors: [a, b], center: UnitPoint(x: 0.5, y: 0.38),
                                         startRadiusFraction: 0, endRadiusFraction: 0.78))
                .opacity(finish.style == .radial ? 1 : 0)
        }
    }

    static func endpoints(_ style: GradientStyle) -> (UnitPoint, UnitPoint) {
        switch style {
        case .horizontal: return (.leading, .trailing)
        case .diagonal: return (.topLeading, .bottomTrailing)
        default: return (.top, .bottom)
        }
    }
}

/// The phone-wide body colour. Watches the setting itself, like the wheel does.
struct BodyBackground: View {
    @EnvironmentObject var pod: PodController

    var body: some View {
        FinishBackground(finish: pod.finish)
            .animation(.easeInOut(duration: 0.3), value: pod.finish)
    }
}

/// Matte, gently raised click wheel. Graphite on dark bodies, white on light ones.
struct WheelPalette {
    let ringTop: Color
    let ringBottom: Color
    let edge: LinearGradient
    let shadow: Color
    let shadowRadius: CGFloat      // in 240-unit design space
    let shadowY: CGFloat
    let grain: Color
    let grainOpacity: Double
    let center: Color
    let centerEdge: Color
    let centerEdgeWidth: CGFloat
    let label: Color

    init(finish: BodyFinish) {
        let light = finish.isLight
        let avg = finish.average
        func mix(_ t: Double, toward v: Double) -> Color {
            Color(red: avg.0 + (v - avg.0) * t, green: avg.1 + (v - avg.1) * t, blue: avg.2 + (v - avg.2) * t)
        }
        if light {
            ringTop = mix(0.82, toward: 1)
            ringBottom = mix(0.68, toward: 1)
            edge = LinearGradient(stops: [
                .init(color: .white, location: 0),
                .init(color: .white.opacity(0.2), location: 0.5),
                .init(color: Color(red: 0.557, green: 0.565, blue: 0.596).opacity(0.55), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            shadow = Color(red: 0.30, green: 0.31, blue: 0.35).opacity(0.35)
            shadowRadius = 10
            shadowY = 6
            grain = .black
            grainOpacity = 0.035
            center = mix(0.9, toward: 1)
            centerEdge = Color.black.opacity(0.1)
            centerEdgeWidth = 1
            label = mix(0.45, toward: 0)
        } else {
            ringTop = mix(0.2, toward: 1)
            ringBottom = mix(0.12, toward: 1)
            edge = LinearGradient(stops: [
                .init(color: .white.opacity(0.20), location: 0),
                .init(color: .white.opacity(0.04), location: 0.35),
                .init(color: .black.opacity(0.0), location: 0.6),
                .init(color: .black.opacity(0.7), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            shadow = Color.black.opacity(0.9)
            shadowRadius = 10
            shadowY = 6
            grain = .white
            grainOpacity = 0.055
            center = mix(0.7, toward: 0)
            centerEdge = .black
            centerEdgeWidth = 1.5
            label = mix(0.45, toward: 1)
        }
    }
}

/// Fine noise tile that gives the wheel its matte finish. Built once.
enum Grain {
    static let image: UIImage = {
        let size = 96
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
        return renderer.image { ctx in
            for y in 0..<size {
                for x in 0..<size {
                    UIColor(white: 1, alpha: CGFloat.random(in: 0...1)).setFill()
                    ctx.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
    }()
}

// MARK: - Fonts

enum PodFont: Int, CaseIterable {
    case helvetica, myriad, rounded, grotesk, serif, mono, pixel

    var title: String {
        switch self {
        case .helvetica: return "Helvetica"
        case .myriad: return "Myriad"
        case .rounded: return "Rounded"
        case .grotesk: return "Grotesk"
        case .serif: return "Serif"
        case .mono: return "Mono"
        case .pixel: return "Pixel"
        }
    }

    func font(_ size: CGFloat, bold: Bool) -> Font {
        switch self {
        case .helvetica:
            return .custom(bold ? "HelveticaNeue-Bold" : "HelveticaNeue", fixedSize: size)
        case .myriad:
            return .custom(bold ? "SourceSans3-Bold" : "SourceSans3-Regular", fixedSize: size)
        case .rounded:
            return .system(size: size, weight: bold ? .bold : .regular, design: .rounded)
        case .grotesk:
            return .custom(bold ? "SpaceGrotesk-Bold" : "SpaceGrotesk-Regular", fixedSize: size)
        case .serif:
            return .custom(bold ? "Fraunces-Bold" : "Fraunces-Regular", fixedSize: size)
        case .mono:
            return .system(size: size * 0.92, weight: bold ? .bold : .regular, design: .monospaced)
        case .pixel:
            return .custom(bold ? "Silkscreen-Bold" : "Silkscreen-Regular", fixedSize: size * 0.8)
        }
    }
}

enum ClickerMode: String, CaseIterable {
    case haptic, sound, both, off

    var title: String {
        switch self {
        case .haptic: return "Haptic"
        case .sound: return "Sound"
        case .both: return "Both"
        case .off: return "Off"
        }
    }

    var next: ClickerMode {
        switch self {
        case .haptic: return .sound
        case .sound: return .both
        case .both: return .off
        case .off: return .haptic
        }
    }
}
