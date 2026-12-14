import SwiftUI

/// Spin to scroll (clockwise = down). Tap the ring for MENU / ⏮ / ⏭ / ▶❚❚, tap the centre to select.
/// Geometry: centre button is 34.5% of the wheel; every label sits exactly halfway between rim and centre.
struct ClickWheel: View {
    @EnvironmentObject var pod: PodController
    let diameter: CGFloat

    @State private var lastAngle: Double?
    @State private var accumulated: Double = 0
    @State private var travel: Double = 0
    @State private var startZone: WheelZone?
    @State private var holdTask: Task<Void, Never>?
    @State private var holdFired = false

    private let stepAngle = Double.pi / 12            // one tick every 15°
    private var r: CGFloat { diameter / 2 }
    private var centerRadius: CGFloat { diameter * 0.1725 }
    private var labelRadius: CGFloat { (r + centerRadius) / 2 }
    private var s: CGFloat { diameter / 240 }          // design units

    var body: some View {
        let palette = WheelPalette(finish: pod.finish)
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [palette.ringTop, palette.ringBottom], startPoint: .top, endPoint: .bottom))
                .shadow(color: palette.shadow, radius: palette.shadowRadius * s, x: 0, y: palette.shadowY * s)

            Image(uiImage: Grain.image)
                .renderingMode(.template)
                .resizable(resizingMode: .tile)
                .foregroundColor(palette.grain)
                .opacity(palette.grainOpacity)
                .clipShape(Circle())
                .allowsHitTesting(false)

            // Soft sheen across the top half: light falling on a raised surface.
            Circle()
                .fill(LinearGradient(colors: [Color.white.opacity(pod.finish.isLight ? 0.5 : 0.045), Color.white.opacity(0)],
                                     startPoint: .top, endPoint: .center))
                .allowsHitTesting(false)

            Circle()
                .strokeBorder(palette.edge, lineWidth: 2.2 * s)

            Text("MENU")
                .font(.system(size: 15 * s, weight: .bold))
                .tracking(0.6 * s)
                .foregroundColor(palette.label)
                .fixedSize()
                .position(x: r, y: r - labelRadius)

            NextGlyph()
                .fill(palette.label)
                .frame(width: 20 * s, height: 13 * s)
                .position(x: r + labelRadius, y: r)

            PreviousGlyph()
                .fill(palette.label)
                .frame(width: 20 * s, height: 13 * s)
                .position(x: r - labelRadius, y: r)

            PlayPauseGlyph()
                .fill(palette.label)
                .frame(width: 23 * s, height: 13 * s)
                .position(x: r, y: r + labelRadius)

            Circle()
                .fill(palette.center)
                .overlay(Circle().stroke(palette.centerEdge, lineWidth: palette.centerEdgeWidth * s))
                // Inset lip: shadow on the top inner edge, catch-light on the bottom, so the button sits below the wheel.
                .overlay(
                    Circle().strokeBorder(
                        LinearGradient(colors: [Color.black.opacity(pod.finish.isLight ? 0.18 : 0.9),
                                                Color.white.opacity(pod.finish.isLight ? 0.9 : 0.09)],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: 2 * s)
                )
                .frame(width: centerRadius * 2, height: centerRadius * 2)
                .brightness(startZone == .center ? -0.06 : 0)
                .position(x: r, y: r)
        }
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
        .gesture(wheelGesture)
        .accessibilityElement()
        .accessibilityLabel("Click wheel")
    }

    private var wheelGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                guard let last = lastAngle else {
                    pod.dismissKeyboard()
                    accumulated = 0
                    travel = 0
                    startZone = zone(at: value.startLocation)
                    lastAngle = angle(of: value.location)
                    holdFired = false
                    holdTask?.cancel()
                    if startZone == .center {
                        // Hold the centre for half a second = long press.
                        holdTask = Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 500_000_000)
                            guard !Task.isCancelled, startZone == .center else { return }
                            // Only Now Playing uses a long press; elsewhere letting go still selects.
                            holdFired = pod.longPressCenter()
                        }
                    }
                    return
                }
                guard startZone != .center else { return }
                let a = angle(of: value.location)
                lastAngle = a
                guard distance(of: value.location) > diameter * 0.075 else { return }

                var delta = a - last
                if delta > .pi { delta -= 2 * .pi }
                if delta < -.pi { delta += 2 * .pi }
                accumulated += delta
                travel += abs(delta)

                while accumulated >= stepAngle { accumulated -= stepAngle; pod.rotate(1) }
                while accumulated <= -stepAngle { accumulated += stepAngle; pod.rotate(-1) }
            }
            .onEnded { value in
                let moved = hypot(value.location.x - value.startLocation.x, value.location.y - value.startLocation.y)
                holdTask?.cancel()
                if !holdFired, moved < 14, travel < 0.2, let z = startZone { pod.press(z) }
                holdFired = false
                lastAngle = nil
                startZone = nil
            }
    }

    private func angle(of p: CGPoint) -> Double { atan2(Double(p.y - r), Double(p.x - r)) }
    private func distance(of p: CGPoint) -> CGFloat { hypot(p.x - r, p.y - r) }

    private func zone(at p: CGPoint) -> WheelZone? {
        let d = distance(of: p)
        if d <= centerRadius { return .center }
        if d > r { return nil }
        let degrees = angle(of: p) * 180 / .pi            // 0 = right, 90 = down
        switch degrees {
        case -135 ..< -45: return .menu
        case -45 ..< 45: return .next
        case 45 ..< 135: return .playPause
        default: return .previous
        }
    }
}

// MARK: - Glyphs (drawn tight to their bounds so they centre exactly)

struct NextGlyph: Shape {                 // ▶▶|  design box 20 × 13
    func path(in rect: CGRect) -> Path {
        let x = rect.width / 20, y = rect.height / 13
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 0, y: 13 * y)); p.addLine(to: CGPoint(x: 8 * x, y: 6.5 * y)); p.closeSubpath()
        p.move(to: CGPoint(x: 8 * x, y: 0)); p.addLine(to: CGPoint(x: 8 * x, y: 13 * y)); p.addLine(to: CGPoint(x: 16 * x, y: 6.5 * y)); p.closeSubpath()
        p.addRect(CGRect(x: 17.2 * x, y: 0, width: 2.8 * x, height: 13 * y))
        return p.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

struct PreviousGlyph: Shape {             // |◀◀  design box 20 × 13
    func path(in rect: CGRect) -> Path {
        let x = rect.width / 20, y = rect.height / 13
        var p = Path()
        p.addRect(CGRect(x: 0, y: 0, width: 2.8 * x, height: 13 * y))
        p.move(to: CGPoint(x: 12 * x, y: 0)); p.addLine(to: CGPoint(x: 12 * x, y: 13 * y)); p.addLine(to: CGPoint(x: 4 * x, y: 6.5 * y)); p.closeSubpath()
        p.move(to: CGPoint(x: 20 * x, y: 0)); p.addLine(to: CGPoint(x: 20 * x, y: 13 * y)); p.addLine(to: CGPoint(x: 12 * x, y: 6.5 * y)); p.closeSubpath()
        return p.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

struct PlayPauseGlyph: Shape {            // ▶❚❚  design box 23 × 13
    func path(in rect: CGRect) -> Path {
        let x = rect.width / 23, y = rect.height / 13
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 0, y: 13 * y)); p.addLine(to: CGPoint(x: 9.5 * x, y: 6.5 * y)); p.closeSubpath()
        p.addRect(CGRect(x: 12.6 * x, y: 0, width: 3.6 * x, height: 13 * y))
        p.addRect(CGRect(x: 19.4 * x, y: 0, width: 3.6 * x, height: 13 * y))
        return p.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}
