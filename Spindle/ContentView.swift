import SwiftUI
import MediaPlayer
import UIKit

/// Proportions measured from a real iPod Classic layout, in units of the phone's width.
struct PodLayout {
    let screen: CGRect
    let wheel: CGRect
    let hold: CGRect
    let screenRadius: CGFloat

    init(size: CGSize, safeTop: CGFloat) {
        let W = size.width, H = size.height
        let hasCutout = safeTop > 24                         // Dynamic Island or notch
        let topF: CGFloat = hasCutout ? 0.187 : 0.09
        let ratio = topF + 0.776 + 0.163 + 0.789 + 0.194     // full height / width
        let u = min(W, H / ratio)
        let extra = max(0, H - u * ratio)

        let sw = 0.905 * u
        let sh = sw * 274 / 320
        var sy = topF * u + extra * 0.2
        if hasCutout { sy = max(sy, safeTop + 0.02 * u) }
        screen = CGRect(x: (W - sw) / 2, y: sy, width: sw, height: sh)

        let d = 0.789 * u
        wheel = CGRect(x: (W - d) / 2, y: sy + sh + 0.163 * u + extra * 0.4, width: d, height: d)

        let hw = 0.133 * u, hh = 0.061 * u
        let cy = hasCutout ? safeTop * 0.5 : max(0.045 * u, hh)
        let cx = W / 2 + u / 2 - 0.143 * u
        hold = CGRect(x: cx - hw / 2, y: cy - hh / 2, width: hw, height: hh)
        screenRadius = 0.016 * u
    }
}

struct ContentView: View {
    @EnvironmentObject var pod: PodController

    var body: some View {
        GeometryReader { geo in
            let layout = PodLayout(size: geo.size, safeTop: ContentView.windowSafeTop)
            let k = layout.screen.width / 320
            ZStack(alignment: .topLeading) {
                BodyBackground()

                VolumeHost(view: pod.volume.view)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .allowsHitTesting(false)

                LCDView(k: k)
                    .frame(width: layout.screen.width, height: layout.screen.height)
                    .clipShape(RoundedRectangle(cornerRadius: layout.screenRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: layout.screenRadius, style: .continuous)
                            .stroke(Color.black.opacity(0.85), lineWidth: 1)
                    )
                    .offset(x: layout.screen.minX, y: layout.screen.minY)

                ClickWheel(diameter: layout.wheel.width)
                    .offset(x: layout.wheel.minX, y: layout.wheel.minY)

                HoldSwitch(size: layout.hold.size)
                    .offset(x: layout.hold.minX, y: layout.hold.minY)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .persistentSystemOverlays(pod.locked ? .hidden : .automatic)
        .defersSystemGestures(on: pod.locked ? .all : [])
        .sheet(item: $pod.pickTarget) { target in
            ColorPickerSheet(
                initial: HexColor.uiColor(target.id == 1 ? pod.custom.c1 : pod.custom.c2),
                onChange: { color in pod.setCustomColor(target.id, color) }
            )
            .presentationDetents([.medium, .large])
        }
    }

    @MainActor static var windowSafeTop: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        return (windows.first(where: { $0.isKeyWindow }) ?? windows.first)?.safeAreaInsets.top ?? 0
    }
}

// MARK: - Hold switch

struct HoldSwitch: View {
    @EnvironmentObject var pod: PodController
    let size: CGSize

    var body: some View {
        let knobW = size.width * 0.47
        let knobH = max(1, size.height - 4)
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: size.height * 0.25, style: .continuous)
                .fill(pod.locked ? Color(red: 0.88, green: 0.46, blue: 0.11) : Color(white: pod.finish.isLight ? 0.55 : 0.2))
            RoundedRectangle(cornerRadius: size.height * 0.15, style: .continuous)
                .fill(Color(white: 0.8))
                .frame(width: knobW, height: knobH)
                .overlay(
                    Image(systemName: pod.locked ? "lock.fill" : "lock.open.fill")
                        .font(.system(size: knobH * 0.58, weight: .bold))
                        .foregroundColor(Color(white: 0.22))
                )
                .offset(x: pod.locked ? size.width - knobW - 2 : 2)
        }
        .frame(width: size.width, height: size.height)
        .padding(12)
        .contentShape(Rectangle())
        .onTapGesture { pod.toggleLock() }
        .padding(-12)
        .accessibilityLabel(pod.locked ? "Unlock Spindle" : "Lock Spindle")
    }
}

// MARK: - UIKit bridges

struct VolumeHost: UIViewRepresentable {
    let view: MPVolumeView
    func makeUIView(context: Context) -> MPVolumeView { view }
    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}

struct ColorPickerSheet: UIViewControllerRepresentable {
    let initial: UIColor
    let onChange: (UIColor) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    func makeUIViewController(context: Context) -> UIColorPickerViewController {
        let vc = UIColorPickerViewController()
        vc.selectedColor = initial
        vc.supportsAlpha = false
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: UIColorPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIColorPickerViewControllerDelegate {
        let onChange: (UIColor) -> Void
        init(onChange: @escaping (UIColor) -> Void) { self.onChange = onChange }

        func colorPickerViewController(_ viewController: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool) {
            onChange(color)
        }
    }
}
