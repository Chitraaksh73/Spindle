import SwiftUI
import UIKit

/// The iPod screen. Everything inside is designed on a 320 × 274 grid and multiplied by `k`,
/// so text stays sharp and proportions hold on every iPhone.
struct LCDView: View {
    @EnvironmentObject var pod: PodController
    let k: CGFloat

    var body: some View {
        let entry = pod.top
        VStack(spacing: 0) {
            HeaderBar(k: k)
            ZStack {
                Group {
                    switch entry.screen {
                    case .nowPlaying:
                        NowPlayingView(k: k)
                    case .search:
                        SearchView(k: k, entry: entry)
                    case .main:
                        MainMenuView(k: k, entry: entry)
                    case .songs, .albums:
                        if pod.isCoverFlow(entry.screen) {
                            CoverFlowView(k: k, items: pod.items(for: entry.screen), selection: entry.selection)
                        } else {
                            MenuList(k: k, items: pod.items(for: entry.screen), selection: entry.selection,
                                     showSelection: true, rows: 7, rowHeight: 36, font: pod.font) { pod.tapRow($0) }
                        }
                    default:
                        MenuList(k: k, items: pod.items(for: entry.screen), selection: entry.selection,
                                 showSelection: true, rows: 7, rowHeight: 36, font: pod.font) { pod.tapRow($0) }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Color.white)
                .id(entry.id)
                .transition(.asymmetric(
                    insertion: .move(edge: pod.goingForward ? .trailing : .leading),
                    removal: .move(edge: pod.goingForward ? .leading : .trailing)
                ))
            }
            .clipped()
        }
        .background(Color.white)
        .overlay(alignment: .top) {
            if let toast = pod.toast {
                Text(toast)
                    .font(.system(size: 13 * k, weight: .medium))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12 * k)
                    .padding(.vertical, 10 * k)
                    .background(RoundedRectangle(cornerRadius: 10 * k).fill(Color.black.opacity(0.84)))
                    .padding(.horizontal, 36 * k)
                    .padding(.top, 104 * k)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: pod.toast)
    }
}

// MARK: - Header

struct HeaderBar: View {
    @EnvironmentObject var pod: PodController
    let k: CGFloat

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                Text(pod.title(for: pod.top.screen))
                    .font(pod.font.font(13 * k, bold: true))
                    .foregroundColor(Color(white: 0.07))
                    .lineLimit(1)
                    .frame(maxWidth: 120 * k, alignment: .leading)
                Spacer(minLength: 0)
                HStack(spacing: 5 * k) {
                    if pod.player.shuffle {
                        Image(systemName: "shuffle")
                            .font(.system(size: 9 * k, weight: .bold))
                            .foregroundColor(Color(white: 0.07))
                    }
                    if pod.player.repeatMode != .off {
                        Image(systemName: pod.player.repeatMode == .one ? "repeat.1" : "repeat")
                            .font(.system(size: 9 * k, weight: .bold))
                            .foregroundColor(Color(white: 0.07))
                    }
                    if pod.player.current != nil {
                        Image(systemName: pod.player.isPlaying ? "play.fill" : "pause.fill")
                            .font(.system(size: 9 * k, weight: .bold))
                            .foregroundColor(podAccent)
                    }
                    BatteryIcon(k: k)
                }
            }
            TimelineView(.everyMinute) { ctx in
                Text(ctx.date, format: .dateTime.hour().minute())
                    .font(pod.font.font(12 * k, bold: true))
                    .foregroundColor(Color(white: 0.07))
            }
        }
        .padding(.horizontal, 8 * k)
        .frame(height: 22 * k)
        .background(Color(white: 0.92))
        .overlay(alignment: .bottom) { Rectangle().fill(Color(white: 0.66)).frame(height: max(0.5, 1 * k)) }
    }
}

struct BatteryIcon: View {
    let k: CGFloat

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { _ in
            let level = UIDevice.current.batteryLevel
            let fraction = CGFloat(level < 0 ? 1 : level)
            let state = UIDevice.current.batteryState
            let charging = state == .charging || state == .full
            let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            // Same colours as the iPhone: yellow in Low Power Mode, green while charging, red when low.
            let fill: Color = lowPower ? Color(red: 1, green: 0.8, blue: 0)
                : charging ? Color(red: 0.2, green: 0.78, blue: 0.35)
                : fraction < 0.2 ? Color(red: 1, green: 0.23, blue: 0.19)
                : Color(white: 0.56)
            HStack(spacing: 0.5 * k) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2 * k).stroke(Color(white: 0.4), lineWidth: 1 * k)
                    RoundedRectangle(cornerRadius: 1 * k)
                        .fill(fill)
                        .frame(width: max(1, 20 * k * fraction), height: 7 * k)
                        .padding(.leading, 2 * k)
                    if charging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 7 * k, weight: .bold))
                            .foregroundColor(lowPower ? Color.black.opacity(0.75) : .white)
                            .frame(width: 24 * k)
                    }
                }
                .frame(width: 24 * k, height: 11 * k)
                RoundedRectangle(cornerRadius: 0.5 * k).fill(Color(white: 0.4)).frame(width: 2 * k, height: 5 * k)
            }
        }
    }
}

// MARK: - Menus

struct MenuList: View {
    let k: CGFloat
    let items: [MenuItem]
    let selection: Int
    let showSelection: Bool
    let rows: Int
    let rowHeight: CGFloat
    let font: PodFont
    let onTap: (Int) -> Void

    var body: some View {
        let sel = min(selection, max(items.count - 1, 0))
        let start = max(0, min(max(0, items.count - rows), sel - rows / 2))
        let end = min(items.count, start + rows)
        VStack(spacing: 0) {
            ForEach(start..<end, id: \.self) { i in
                MenuRow(k: k, item: items[i], selected: showSelection && i == sel, height: rowHeight, font: font)
                    .contentShape(Rectangle())
                    .onTapGesture { onTap(i) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct MenuRow: View {
    let k: CGFloat
    let item: MenuItem
    let selected: Bool
    let height: CGFloat
    let font: PodFont

    var body: some View {
        let ink = selected ? Color.white : Color(white: 0.07)
        let soft = selected ? Color(red: 0.89, green: 0.92, blue: 0.98) : Color(white: 0.48)
        HStack(spacing: 6 * k) {
            Text(item.title)
                .font((item.preview ?? font).font(16 * k, bold: true))
                .foregroundColor(ink)
                .lineLimit(1)
            if let sub = item.subtitle {
                Text(sub)
                    .font(font.font(12 * k, bold: false))
                    .foregroundColor(soft)
                    .lineLimit(1)
            }
            Spacer(minLength: 4 * k)
            if let detail = item.detail {
                Text(detail)
                    .font(font.font(14 * k, bold: false))
                    .foregroundColor(soft)
                    .lineLimit(1)
            }
            if item.check {
                Image(systemName: "checkmark")
                    .font(.system(size: 13 * k, weight: .bold))
                    .foregroundColor(ink)
            }
            if let swatch = item.swatch {
                FinishBackground(finish: swatch)
                    .frame(width: 18 * k, height: 18 * k)
                    .clipShape(RoundedRectangle(cornerRadius: 5 * k, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 5 * k, style: .continuous).stroke(Color.black.opacity(0.18), lineWidth: 1))
            }
            if item.chevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13 * k, weight: .bold))
                    .foregroundColor(ink)
            }
        }
        .padding(.leading, 9 * k)
        .padding(.trailing, 10 * k)
        .frame(height: height * k)
        .background(selected ? podAccent : Color.clear)
    }
}

struct MainMenuView: View {
    @EnvironmentObject var pod: PodController
    let k: CGFloat
    let entry: Entry

    var body: some View {
        HStack(spacing: 0) {
            MenuList(k: k, items: pod.items(for: .main), selection: entry.selection,
                     showSelection: true, rows: 7, rowHeight: 36, font: pod.font) { pod.tapRow($0) }
                .frame(width: 160 * k)
            Rectangle().fill(Color(white: 0.83)).frame(width: max(0.5, 1 * k))
            ArtTile(image: pod.mainArtwork, size: 159 * k)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { pod.tapMainArt() }
        }
    }
}

struct ArtTile: View {
    let image: UIImage?
    let size: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [Color(white: 0.82), Color(white: 0.62)], startPoint: .top, endPoint: .bottom)
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.32, weight: .semibold))
                        .foregroundColor(.white.opacity(0.9))
                }
            }
        }
        .frame(width: size, height: size)
        .clipped()
    }
}

// MARK: - Cover Flow

struct CoverFlowView: View {
    @EnvironmentObject var pod: PodController
    let k: CGFloat
    let items: [MenuItem]
    let selection: Int

    var body: some View {
        let sel = min(selection, max(items.count - 1, 0))
        let lo = max(0, sel - 4)
        let hi = min(items.count - 1, sel + 4)
        let size: CGFloat = 136 * k
        ZStack {
            Color.black
            ForEach(lo...hi, id: \.self) { i in
                let o: Int = i - sel
                let side: CGFloat = CGFloat(o.signum())
                let x: CGFloat = o == 0 ? 160 * k : 160 * k + side * (84 + 28 * CGFloat(abs(o))) * k
                let tilt: Double = o > 0 ? -68 : (o < 0 ? 68 : 0)
                let image: UIImage? = items[i].art.flatMap { pod.library.artwork(for: $0) }
                ReflectedCover(image: image, size: size)
                    .contentShape(Rectangle())
                    .onTapGesture { pod.tapCover(i) }
                    .rotation3DEffect(.degrees(tilt), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                    .scaleEffect(o == 0 ? 1 : 0.92)
                    .position(x: x, y: 98 * k)
                    .opacity(abs(o) > 3 ? 0 : 1)
                    .allowsHitTesting(abs(o) <= 3)
                    .zIndex(Double(100 - abs(o)))
            }
            VStack(spacing: 1 * k) {
                Text(items[sel].title)
                    .font(pod.font.font(14 * k, bold: true))
                    .foregroundColor(.white)
                if let sub = items[sel].subtitle {
                    Text(sub)
                        .font(pod.font.font(12 * k, bold: false))
                        .foregroundColor(Color(white: 0.67))
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 16 * k)
            .frame(width: 320 * k)
            .position(x: 160 * k, y: 207 * k)
            .zIndex(200)
            .allowsHitTesting(false)
        }
        .frame(width: 320 * k, height: 252 * k)
        .clipped()
        .animation(.easeOut(duration: 0.25), value: sel)
    }
}

struct ReflectedCover: View {
    let image: UIImage?
    let size: CGFloat

    var body: some View {
        ArtTile(image: image, size: size)
            .overlay(alignment: .top) {
                ArtTile(image: image, size: size)
                    .scaleEffect(x: 1, y: -1)
                    .frame(height: size * 0.55, alignment: .top)
                    .clipped()
                    .mask(LinearGradient(colors: [Color.black.opacity(0.32), Color.clear], startPoint: .top, endPoint: .bottom))
                    .offset(y: size + 1)
                    .allowsHitTesting(false)
            }
    }
}

// MARK: - Search

struct SearchView: View {
    @EnvironmentObject var pod: PodController
    @FocusState private var typing: Bool
    let k: CGFloat
    let entry: Entry

    var body: some View {
        let results = pod.items(for: .search)
        let keys = PodController.keys
        let shown = 7
        let s0 = max(0, min(keys.count - shown, pod.keyIndex - 3))
        VStack(spacing: 0) {
            HStack(spacing: 6 * k) {
                Image(systemName: "magnifyingglass").font(.system(size: 14 * k, weight: .semibold)).foregroundColor(Color(white: 0.54))
                Text(pod.query).font(pod.font.font(15 * k, bold: true)).foregroundColor(Color(white: 0.07)).lineLimit(1)
                Rectangle().fill(podAccent).frame(width: 1.5 * k, height: 17 * k)
                if pod.query.isEmpty {
                    Text("Tap to type, or spin and press").font(pod.font.font(13 * k, bold: false)).foregroundColor(Color(white: 0.65)).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9 * k)
            .frame(height: 30 * k)
            .overlay(RoundedRectangle(cornerRadius: 7 * k).stroke(Color(white: 0.73), lineWidth: 1))
            .padding(.horizontal, 9 * k)
            .padding(.top, 7 * k)
            .padding(.bottom, 3 * k)
            .contentShape(Rectangle())
            .onTapGesture { typing = true }
            .background(
                TextField("", text: $pod.query)
                    .focused($typing)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { pod.submitSearch() }
                    .onChange(of: pod.query) { _ in pod.queryEdited() }
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
            )

            Group {
                if results.isEmpty {
                    Text(pod.query.isEmpty ? "Search songs, artists and albums." : "No songs match.")
                        .font(pod.font.font(13 * k, bold: false))
                        .foregroundColor(Color(white: 0.6))
                        .padding(.horizontal, 12 * k)
                        .padding(.top, 10 * k)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    MenuList(k: k, items: results, selection: entry.selection, showSelection: pod.searchFocus == .results,
                             rows: 4, rowHeight: 32, font: pod.font) { pod.tapRow($0) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            HStack(spacing: 3 * k) {
                ForEach(s0..<(s0 + shown), id: \.self) { i in
                    let on = i == pod.keyIndex && pod.searchFocus == .keys
                    KeyLabel(key: keys[i], k: k, font: pod.font)
                        .foregroundColor(on ? .white : Color(white: 0.2))
                        .frame(maxWidth: .infinity)
                        .frame(height: 28 * k)
                        .background(RoundedRectangle(cornerRadius: 5 * k).fill(on ? podAccent : Color.clear))
                        .contentShape(Rectangle())
                        .onTapGesture { pod.tapKey(i) }
                }
            }
            .padding(.horizontal, 7 * k)
            .padding(.top, 5 * k)
            .padding(.bottom, 6 * k)
            .overlay(alignment: .top) { Rectangle().fill(Color(white: 0.89)).frame(height: 1) }
        }
    }
}

struct KeyLabel: View {
    let key: String
    let k: CGFloat
    let font: PodFont

    var body: some View {
        switch key {
        case " ": Image(systemName: "space").font(.system(size: 14 * k, weight: .bold))
        case "DEL": Image(systemName: "delete.left").font(.system(size: 14 * k, weight: .bold))
        case "GO": Image(systemName: "list.bullet").font(.system(size: 14 * k, weight: .bold))
        default: Text(key).font(font.font(15 * k, bold: true))
        }
    }
}

// MARK: - Now Playing

struct NowPlayingView: View {
    @EnvironmentObject var pod: PodController
    let k: CGFloat

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            content
        }
    }

    @ViewBuilder private var content: some View {
        let player = pod.player
        if let song = player.current, pod.showLyrics {
            LyricsPane(k: k, song: song)
        } else if let song = player.current {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(player.index + 1) of \(player.queue.count)\(pod.scrubbing ? " · scrubbing" : "")")
                    .font(pod.font.font(12 * k, bold: false))
                    .foregroundColor(Color(white: 0.54))
                    .frame(height: 14 * k)

                HStack(spacing: 18 * k) {
                    ReflectedArt(image: player.artwork, size: 128 * k)
                        .frame(width: 136 * k, height: 172 * k, alignment: .topLeading)
                        .padding(.top, 4 * k)
                        .contentShape(Rectangle())
                        .onTapGesture { pod.tapNowPlayingArt() }
                    VStack(alignment: .leading, spacing: 3 * k) {
                        Text(song.title).font(pod.font.font(15 * k, bold: true)).lineLimit(2)
                        Text(song.artist).font(pod.font.font(14 * k, bold: false)).lineLimit(1)
                        Text(song.album).font(pod.font.font(14 * k, bold: false)).lineLimit(1)
                    }
                    .foregroundColor(Color(white: 0.07))
                    Spacer(minLength: 0)
                }
                .frame(maxHeight: .infinity)

                if pod.showVolume {
                    HStack(spacing: 10 * k) {
                        Image(systemName: "speaker.fill").font(.system(size: 12 * k)).frame(width: 18 * k)
                        PodBar(k: k, fraction: Double(pod.barDrag?.kind == .volume ? Float(pod.barDrag!.fraction) : pod.volume.level), diamond: false) { f, end in
                            pod.dragBar(.volume, fraction: f, ended: end)
                        }
                        Image(systemName: "speaker.wave.3.fill").font(.system(size: 12 * k)).frame(width: 18 * k)
                    }
                    .foregroundColor(Color(white: 0.4))
                    .frame(height: 24 * k)
                } else {
                    let duration = max(player.duration, 0.01)
                    let shownTime = pod.barDrag?.kind == .time ? pod.barDrag!.fraction * duration : player.currentTime
                    HStack(spacing: 8 * k) {
                        Text(Self.format(shownTime)).frame(width: 38 * k, alignment: .leading)
                        PodBar(k: k, fraction: shownTime / duration, diamond: pod.scrubbing) { f, end in
                            pod.dragBar(.time, fraction: f, ended: end)
                        }
                        Text("-" + Self.format(duration - shownTime)).frame(width: 42 * k, alignment: .trailing)
                    }
                    .font(pod.font.font(13 * k, bold: true).monospacedDigit())
                    .foregroundColor(Color(white: 0.1))
                    .frame(height: 24 * k)
                }
            }
            .padding(.horizontal, 12 * k)
            .padding(.top, 10 * k)
            .padding(.bottom, 9 * k)
        } else {
            Text("Nothing playing")
                .font(pod.font.font(15 * k, bold: false))
                .foregroundColor(Color(white: 0.6))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    static func format(_ t: Double) -> String {
        guard t.isFinite else { return "0:00" }
        let s = max(0, Int(t.rounded(.down)))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

// MARK: - Lyrics

struct LyricsPane: View {
    @EnvironmentObject var pod: PodController
    let k: CGFloat
    let song: Song

    var body: some View {
        // Own clock: redraws 4× a second so the time and the sung line keep moving.
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            pane
        }
        .task(id: song.id) { pod.loadLyrics(for: song) }
    }

    @ViewBuilder private var pane: some View {
        let store = pod.lyrics
        let player = pod.player
        let synced = store.state == .synced
        let now = player.currentTime
        let current: Int? = synced ? pod.lyricsLine(at: now) : nil
        let focus: Int = pod.lyricsManual ?? current ?? 0
        VStack(spacing: 0) {
            HStack(spacing: 10 * k) {
                ArtTile(image: player.artwork, size: 56 * k)
                    .contentShape(Rectangle())
                    .onTapGesture { pod.tapNowPlayingArt() }
                VStack(alignment: .leading, spacing: 2 * k) {
                    Text(song.title).font(pod.font.font(15 * k, bold: true)).foregroundColor(Color(white: 0.07))
                    Text(song.artist).font(pod.font.font(14 * k, bold: false)).foregroundColor(Color(white: 0.2))
                    Text(song.album).font(pod.font.font(13 * k, bold: false)).foregroundColor(Color(white: 0.5))
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12 * k)
            .frame(height: 74 * k)
            .overlay(alignment: .bottom) { Rectangle().fill(Color(white: 0.89)).frame(height: 1) }

            Group {
                if synced || store.state == .plain {
                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 9 * k) {
                                ForEach(store.lines) { line in
                                    let on = line.id == current
                                    Text(line.text)
                                        .font(pod.font.font((on ? 16 : 14) * k, bold: on))
                                        .foregroundColor(lineColor(id: line.id, current: current, synced: synced))
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .id(line.id)
                                }
                            }
                            .padding(.horizontal, 14 * k)
                            .padding(.vertical, 60 * k)
                            .animation(.easeInOut(duration: 0.25), value: current)
                        }
                        .scrollDisabled(true)
                        .onAppear { proxy.scrollTo(focus, anchor: .center) }
                        .onChange(of: focus) { f in
                            withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo(f, anchor: .center) }
                        }
                    }
                } else {
                    Text(message(store.state))
                        .font(pod.font.font(14 * k, bold: false))
                        .foregroundColor(Color(white: 0.55))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20 * k)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            let duration = max(player.duration, 0.01)
            let shown = pod.barDrag?.kind == .time ? pod.barDrag!.fraction * duration : now
            HStack(spacing: 8 * k) {
                Text(NowPlayingView.format(shown)).frame(width: 38 * k, alignment: .leading)
                PodBar(k: k, fraction: shown / duration, diamond: false) { f, end in
                    pod.dragBar(.time, fraction: f, ended: end)
                }
                Text("-" + NowPlayingView.format(duration - shown)).frame(width: 42 * k, alignment: .trailing)
            }
            .font(pod.font.font(13 * k, bold: true).monospacedDigit())
            .foregroundColor(Color(white: 0.1))
            .frame(height: 24 * k)
            .padding(.horizontal, 12 * k)
            .padding(.bottom, 9 * k)
        }
    }

    private func lineColor(id: Int, current: Int?, synced: Bool) -> Color {
        guard synced else { return Color(white: 0.1) }
        guard let current else { return Color(white: 0.6) }
        if id == current { return Color(white: 0.07) }
        return id < current ? Color(white: 0.8) : Color(white: 0.6)
    }

    private func message(_ state: LyricsState) -> String {
        switch state {
        case .idle, .loading: return "Finding lyrics…"
        case .instrumental: return "Instrumental"
        case .failed: return "Couldn't load lyrics.\nCheck your internet."
        default: return "No lyrics found"
        }
    }
}

struct ReflectedArt: View {
    let image: UIImage?
    let size: CGFloat

    var body: some View {
        VStack(spacing: 1) {
            ArtTile(image: image, size: size)
            ArtTile(image: image, size: size)
                .scaleEffect(x: 1, y: -1)
                .frame(height: size * 0.28, alignment: .top)
                .clipped()
                .mask(LinearGradient(colors: [Color.black.opacity(0.3), Color.clear], startPoint: .top, endPoint: .bottom))
        }
        .rotation3DEffect(.degrees(20), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.6)
    }
}

/// Tap or drag anywhere on the bar.
struct PodBar: View {
    let k: CGFloat
    let fraction: Double
    let diamond: Bool
    let onDrag: (Double, Bool) -> Void

    var body: some View {
        GeometryReader { g in
            let w = max(g.size.width, 1)
            let x = w * CGFloat(max(0, min(1, fraction)))
            ZStack(alignment: .leading) {
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(white: 0.89))
                    Rectangle().fill(podAccent).frame(width: x)
                }
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color(white: 0.7), lineWidth: 1))
                .frame(height: 11 * k)

                if diamond {
                    Rectangle()
                        .fill(Color.white)
                        .overlay(Rectangle().stroke(podAccent, lineWidth: 1.5))
                        .frame(width: 10 * k, height: 10 * k)
                        .rotationEffect(.degrees(45))
                        .offset(x: x - 5 * k)
                }
            }
            .frame(width: w, height: g.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in onDrag(Double(v.location.x / w), false) }
                    .onEnded { v in onDrag(Double(v.location.x / w), true) }
            )
        }
        .frame(height: 24 * k)
    }
}
