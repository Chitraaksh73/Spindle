import SwiftUI
import Combine
import AudioToolbox
import UIKit

enum Screen: Hashable {
    case main, music, search, playlists, artists, settings, body, custom, font, nowPlaying
    case albums(artist: String?)
    case songs(artist: String?, album: String?, playlist: Int?)
}

struct Entry: Equatable {
    let id = UUID()
    var screen: Screen
    var selection: Int = 0
}

enum MenuAction {
    case push(Screen)
    case play([Song], Int)
    case shuffleAll, requestAccess, openSettings
    case toggleShuffle, cycleRepeat, cycleClicker, cycleStyle, swapColors
    case preset(Int)
    case font(PodFont)
    case pickColor(Int)
    case none
}

/// Where a Cover Flow cover gets its picture.
enum CoverArt {
    case song(Song)
    case album(Album)
    case blank
}

struct MenuItem {
    var title: String
    var detail: String? = nil
    var subtitle: String? = nil
    var chevron: Bool = false
    var check: Bool = false
    var swatch: BodyFinish? = nil
    var preview: PodFont? = nil
    var art: CoverArt? = nil
    var action: MenuAction = .none
}

enum WheelZone { case menu, next, previous, playPause, center }
enum SearchFocus { case keys, results }
enum BarKind { case time, volume }

struct BarDrag {
    let kind: BarKind
    var fraction: Double
}

struct PickTarget: Identifiable {
    let id: Int
}

/// Spindle's "firmware": menus, navigation, wheel input and settings.
@MainActor
final class PodController: ObservableObject {
    static let keys: [String] = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".map { String($0) } + [" ", "DEL", "GO"]

    @Published private(set) var stack: [Entry] = [Entry(screen: .main)]
    @Published private(set) var goingForward = true
    @Published private(set) var scrubbing = false
    @Published private(set) var volumeUntil = Date.distantPast
    @Published private(set) var barDrag: BarDrag?
    @Published private(set) var toast: String?
    @Published private(set) var locked = UIAccessibility.isGuidedAccessEnabled
    @Published var query = ""
    @Published private(set) var keyIndex = 0
    @Published private(set) var searchFocus: SearchFocus = .keys
    @Published var pickTarget: PickTarget?
    @Published private(set) var showLyrics = false
    @Published private(set) var lyricsManual: Int?

    @Published private(set) var themeIndex: Int {
        didSet { UserDefaults.standard.set(themeIndex, forKey: "spindle.theme") }
    }
    @Published private(set) var custom: BodyFinish {
        didSet {
            let d = UserDefaults.standard
            d.set(custom.style.rawValue, forKey: "spindle.custom.style")
            d.set(custom.c1, forKey: "spindle.custom.c1")
            d.set(custom.c2, forKey: "spindle.custom.c2")
        }
    }
    @Published private(set) var font: PodFont {
        didSet { UserDefaults.standard.set(font.rawValue, forKey: "spindle.font") }
    }
    @Published private(set) var clicker: ClickerMode {
        didSet { UserDefaults.standard.set(clicker.rawValue, forKey: "spindle.clicker") }
    }

    let library: MusicLibrary
    let player: PodPlayer
    let volume: SystemVolume
    let lyrics = LyricsStore()

    private var bag = Set<AnyCancellable>()
    private var toastTask: Task<Void, Never>?
    private var lyricsResume: Task<Void, Never>?
    private let tickHaptic = UISelectionFeedbackGenerator()
    private let pressHaptic = UIImpactFeedbackGenerator(style: .rigid)

    init() {
        library = MusicLibrary()
        player = PodPlayer()
        volume = SystemVolume()
        let d = UserDefaults.standard
        themeIndex = d.object(forKey: "spindle.theme") as? Int ?? 0
        custom = BodyFinish(
            name: "Custom",
            style: GradientStyle(rawValue: d.string(forKey: "spindle.custom.style") ?? "") ?? .diagonal,
            c1: d.string(forKey: "spindle.custom.c1") ?? "#30285c",
            c2: d.string(forKey: "spindle.custom.c2") ?? "#c39aab"
        )
        font = PodFont(rawValue: d.integer(forKey: "spindle.font")) ?? .helvetica
        clicker = ClickerMode(rawValue: d.string(forKey: "spindle.clicker") ?? "") ?? .both

        library.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        player.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        volume.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        lyrics.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)

        // The hold switch mirrors Guided Access: on = locked (knob right), off = unlocked (knob left).
        NotificationCenter.default.publisher(for: UIAccessibility.guidedAccessStatusDidChangeNotification)
            .merge(with: NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.syncGuidedAccess() }
            .store(in: &bag)
        tickHaptic.prepare()
        pressHaptic.prepare()
    }

    var top: Entry { stack[stack.count - 1] }

    var finish: BodyFinish {
        BodyFinish.presets.indices.contains(themeIndex) ? BodyFinish.presets[themeIndex] : custom
    }

    var showVolume: Bool { barDrag?.kind == .volume || Date() < volumeUntil }

    var mainArtwork: UIImage? { player.artwork ?? library.coverArt }

    var searchResults: [Song] { library.search(query) }

    // MARK: - Menus

    func title(for screen: Screen) -> String {
        switch screen {
        case .main: return "Spindle"
        case .music: return "Music"
        case .search: return "Search"
        case .playlists: return "Playlists"
        case .artists: return "Artists"
        case .albums(let artist): return artist ?? "Albums"
        case .songs(let artist, let album, let playlist):
            if let playlist, library.playlists.indices.contains(playlist) { return library.playlists[playlist].name }
            return album ?? artist ?? "Songs"
        case .settings: return "Settings"
        case .body: return "Body"
        case .custom: return "Custom"
        case .font: return "Font"
        case .nowPlaying: return showLyrics ? "Lyrics" : "Now Playing"
        }
    }

    func items(for screen: Screen) -> [MenuItem] {
        let emptyLibrary = [MenuItem(title: library.isLoading ? "Loading…" : "No songs in your library")]

        switch screen {
        case .main:
            var list: [MenuItem]
            switch library.access {
            case .authorized:
                list = [
                    MenuItem(title: "Music", chevron: true, action: .push(.music)),
                    MenuItem(title: "Search", chevron: true, action: .push(.search)),
                    MenuItem(title: "Shuffle Songs", action: .shuffleAll),
                    MenuItem(title: "Settings", chevron: true, action: .push(.settings))
                ]
            case .unknown:
                list = [
                    MenuItem(title: "Allow Apple Music", chevron: true, action: .requestAccess),
                    MenuItem(title: "Settings", chevron: true, action: .push(.settings))
                ]
            case .denied:
                list = [
                    MenuItem(title: "Allow in iPhone Settings", chevron: true, action: .openSettings),
                    MenuItem(title: "Settings", chevron: true, action: .push(.settings))
                ]
            }
            if player.current != nil {
                list.append(MenuItem(title: "Now Playing", chevron: true, action: .push(.nowPlaying)))
            }
            return list

        case .music:
            return [
                MenuItem(title: "Playlists", chevron: true, action: .push(.playlists)),
                MenuItem(title: "Artists", chevron: true, action: .push(.artists)),
                MenuItem(title: "Albums", chevron: true, action: .push(.albums(artist: nil))),
                MenuItem(title: "Songs", chevron: true, action: .push(.songs(artist: nil, album: nil, playlist: nil)))
            ]

        case .playlists:
            if library.playlists.isEmpty { return [MenuItem(title: library.isLoading ? "Loading…" : "No playlists")] }
            return library.playlists.enumerated().map { i, p in
                MenuItem(title: p.name, chevron: true, action: .push(.songs(artist: nil, album: nil, playlist: i)))
            }

        case .artists:
            if library.artists.isEmpty { return emptyLibrary }
            return library.artists.map { MenuItem(title: $0, chevron: true, action: .push(.albums(artist: $0))) }

        case .albums(let artist):
            let albums = artist.map { name in library.albums.filter { $0.songs.contains { $0.artist == name } } } ?? library.albums
            if albums.isEmpty { return emptyLibrary }
            var list = albums.map {
                MenuItem(title: $0.title, subtitle: $0.artist, chevron: true, art: .album($0),
                         action: .push(.songs(artist: artist, album: $0.title, playlist: nil)))
            }
            if let artist {
                list.insert(MenuItem(title: "All Songs", subtitle: artist, chevron: true, art: .blank,
                                     action: .push(.songs(artist: artist, album: nil, playlist: nil))), at: 0)
            }
            return list

        case .songs(let artist, let album, let playlist):
            let songs: [Song]
            if let playlist, library.playlists.indices.contains(playlist) {
                songs = library.playlists[playlist].songs
            } else {
                songs = library.songs(artist: artist, album: album)
            }
            if songs.isEmpty { return emptyLibrary }
            return songs.enumerated().map { i, s in MenuItem(title: s.title, subtitle: s.artist, art: .song(s), action: .play(songs, i)) }

        case .search:
            let results = searchResults
            return results.enumerated().map { i, s in MenuItem(title: s.title, subtitle: s.artist, action: .play(results, i)) }

        case .settings:
            return [
                MenuItem(title: "Shuffle", detail: player.shuffle ? "Songs" : "Off", action: .toggleShuffle),
                MenuItem(title: "Repeat", detail: player.repeatMode.title, action: .cycleRepeat),
                MenuItem(title: "Clicker", detail: clicker.title, action: .cycleClicker),
                MenuItem(title: "Body", detail: finish.name, chevron: true, action: .push(.body)),
                MenuItem(title: "Font", detail: font.title, chevron: true, action: .push(.font))
            ]

        case .body:
            var list = BodyFinish.presets.enumerated().map { i, p in
                MenuItem(title: p.name, check: themeIndex == i, swatch: p, action: .preset(i))
            }
            list.append(MenuItem(title: "Custom", chevron: true, check: !BodyFinish.presets.indices.contains(themeIndex),
                                 swatch: custom, action: .push(.custom)))
            return list

        case .custom:
            var list = [
                MenuItem(title: "Style", detail: custom.style.title, action: .cycleStyle),
                MenuItem(title: "Colour 1", swatch: BodyFinish(name: "", style: .solid, c1: custom.c1, c2: custom.c1), action: .pickColor(1))
            ]
            if custom.style != .solid {
                list.append(MenuItem(title: "Colour 2", swatch: BodyFinish(name: "", style: .solid, c1: custom.c2, c2: custom.c2), action: .pickColor(2)))
                list.append(MenuItem(title: "Swap Colours", action: .swapColors))
            }
            return list

        case .font:
            return PodFont.allCases.map { f in
                MenuItem(title: f.title, check: f == font, preview: f, action: .font(f))
            }

        case .nowPlaying:
            return []
        }
    }

    // MARK: - Wheel input

    func rotate(_ step: Int) {
        let screen = top.screen
        if screen == .nowPlaying {
            guard player.current != nil else { return }
            if showLyrics {
                scrollLyrics(step)
                return
            }
            if scrubbing {
                player.seek(by: Double(step))
            } else {
                volume.set(volume.level + Float(step) / 16)
                volumeUntil = Date().addingTimeInterval(1.5)
            }
            tick()
            return
        }
        if screen == .search && searchFocus == .keys {
            let k = max(0, min(PodController.keys.count - 1, keyIndex + step))
            if k != keyIndex { keyIndex = k; tick() }
            return
        }
        let count = items(for: screen).count
        guard count > 0 else { return }
        let current = min(top.selection, count - 1)
        let new = max(0, min(count - 1, current + step))
        guard new != top.selection else { return }
        if isCoverFlow(screen) {
            withAnimation(.easeOut(duration: 0.25)) { stack[stack.count - 1].selection = new }
        } else {
            stack[stack.count - 1].selection = new
        }
        tick()
    }

    func press(_ zone: WheelZone) {
        thunk()
        switch zone {
        case .menu: back()
        case .next: player.next()
        case .previous: player.previous()
        case .playPause: player.togglePlayPause()
        case .center: select()
        }
    }

    func tapRow(_ index: Int) {
        stack[stack.count - 1].selection = index
        if top.screen == .search { searchFocus = .results }
        thunk()
        select()
    }

    func tapKey(_ index: Int) {
        keyIndex = index
        searchFocus = .keys
        thunk()
        typeKey(PodController.keys[index])
    }

    func tapMainArt() {
        thunk()
        if player.current == nil {
            guard !library.songs.isEmpty else { showToast("No songs in your library"); return }
            player.shuffleAll(library.songs)
        }
        push(.nowPlaying)
    }

    private func select() {
        let screen = top.screen
        if screen == .nowPlaying {
            // Centre press toggles scrubbing (or closes lyrics); hold the centre for lyrics.
            guard player.current != nil else { return }
            if showLyrics {
                closeLyrics()
            } else {
                scrubbing.toggle()
            }
            return
        }
        if screen == .search && searchFocus == .keys {
            typeKey(PodController.keys[keyIndex])
            return
        }
        let list = items(for: screen)
        guard !list.isEmpty else { return }
        perform(list[min(top.selection, list.count - 1)].action)
    }

    private func perform(_ action: MenuAction) {
        switch action {
        case .push(let s):
            push(s)
        case .play(let songs, let i):
            player.play(songs, startAt: i)
            push(.nowPlaying)
        case .shuffleAll:
            guard !library.songs.isEmpty else { showToast("No songs in your library"); return }
            player.shuffleAll(library.songs)
            push(.nowPlaying)
        case .requestAccess:
            library.requestAccess()
        case .openSettings:
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        case .toggleShuffle:
            player.shuffle.toggle()
        case .cycleRepeat:
            player.repeatMode = player.repeatMode.next
        case .cycleClicker:
            clicker = clicker.next
        case .preset(let i):
            withAnimation(.easeInOut(duration: 0.3)) { themeIndex = i }
        case .cycleStyle:
            withAnimation(.easeInOut(duration: 0.3)) {
                custom.style = custom.style.next
                themeIndex = -1
            }
        case .swapColors:
            withAnimation(.easeInOut(duration: 0.3)) {
                let c = custom.c1
                custom.c1 = custom.c2
                custom.c2 = c
                themeIndex = -1
            }
        case .pickColor(let i):
            pickTarget = PickTarget(id: i)
        case .font(let f):
            font = f
        case .none:
            break
        }
    }

    func setCustomColor(_ which: Int, _ color: UIColor) {
        let hex = HexColor.hex(color)
        if which == 1 { custom.c1 = hex } else { custom.c2 = hex }
        themeIndex = -1
    }

    // MARK: - Cover Flow

    /// Song and album lists show as Cover Flow (once the library has loaded).
    func isCoverFlow(_ screen: Screen) -> Bool {
        switch screen {
        case .songs, .albums: return items(for: screen).contains { $0.art != nil }
        default: return false
        }
    }

    func tapCover(_ index: Int) {
        if index == top.selection {
            tapRow(index)
        } else {
            thunk()
            withAnimation(.easeOut(duration: 0.3)) { stack[stack.count - 1].selection = index }
        }
    }

    // MARK: - Lyrics

    /// Long press on the centre button: show or hide lyrics on Now Playing.
    @discardableResult
    func longPressCenter() -> Bool {
        guard top.screen == .nowPlaying, player.current != nil else { return false }
        pressHaptic.impactOccurred(intensity: 1)
        pressHaptic.prepare()
        if showLyrics { closeLyrics() } else { openLyrics() }
        return true
    }

    func tapNowPlayingArt() {
        thunk()
        openLyrics()
    }

    private func openLyrics() {
        guard let song = player.current else { return }
        scrubbing = false
        lyricsManual = nil
        lyrics.load(song)
        withAnimation(.easeInOut(duration: 0.2)) { showLyrics = true }
    }

    private func closeLyrics() {
        lyricsResume?.cancel()
        lyricsManual = nil
        withAnimation(.easeInOut(duration: 0.2)) { showLyrics = false }
    }

    /// Called when the song changes while lyrics are on screen.
    func loadLyrics(for song: Song) {
        lyricsResume?.cancel()
        lyricsManual = nil
        lyrics.load(song)
    }

    /// The line being sung right now (timed lyrics only).
    func lyricsLine(at time: Double) -> Int? {
        guard lyrics.state == .synced else { return nil }
        var found: Int?
        for line in lyrics.lines {
            guard let t = line.time else { continue }
            if t <= time + 0.25 { found = line.id } else { break }
        }
        return found
    }

    /// Spinning scrolls the lyrics by hand; timed lyrics snap back 1.5 s after you stop.
    private func scrollLyrics(_ step: Int) {
        let count = lyrics.lines.count
        guard count > 0 else { return }
        let base = lyricsManual ?? lyricsLine(at: player.currentTime) ?? 0
        let n = max(0, min(count - 1, base + step))
        guard n != lyricsManual else { return }
        lyricsManual = n
        tick()
        lyricsResume?.cancel()
        guard lyrics.state == .synced else { return }
        lyricsResume = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self?.lyricsManual = nil
        }
    }

    // MARK: - Search

    func typeKey(_ key: String) {
        switch key {
        case "DEL":
            if !query.isEmpty { query.removeLast() }
        case "GO":
            if searchResults.isEmpty {
                showToast(query.isEmpty ? "Type something first" : "No matches")
            } else {
                searchFocus = .results
                stack[stack.count - 1].selection = 0
            }
            return
        default:
            query += key
        }
        stack[stack.count - 1].selection = 0
    }

    func queryEdited() {
        let upper = query.uppercased()
        if upper != query { query = upper }
        searchFocus = .keys
        if top.screen == .search { stack[stack.count - 1].selection = 0 }
    }

    func submitSearch() {
        if !searchResults.isEmpty {
            searchFocus = .results
            stack[stack.count - 1].selection = 0
        }
    }

    // MARK: - Time and volume bars

    func dragBar(_ kind: BarKind, fraction: Double, ended: Bool) {
        let f = max(0, min(1, fraction))
        if barDrag == nil { thunk() }
        switch kind {
        case .time:
            if ended {
                player.seek(to: f * player.duration)
                barDrag = nil
            } else {
                barDrag = BarDrag(kind: .time, fraction: f)
            }
        case .volume:
            volume.set(Float(f))
            if ended {
                barDrag = nil
                volumeUntil = Date().addingTimeInterval(1.5)
            } else {
                barDrag = BarDrag(kind: .volume, fraction: f)
            }
        }
    }

    // MARK: - Hold switch

    /// The switch can't start Guided Access itself (iOS doesn't allow it), so a tap explains how.
    func toggleLock() {
        thunk()
        showToast(locked ? "Triple-click the side button to unlock." : "Triple-click the side button to lock.")
    }

    private func syncGuidedAccess() {
        let on = UIAccessibility.isGuidedAccessEnabled
        guard on != locked else { return }
        withAnimation(.easeInOut(duration: 0.2)) { locked = on }
        showToast(on ? "Locked" : "Unlocked")
    }

    // MARK: - Navigation

    private func push(_ screen: Screen) {
        if top.screen == screen { return }
        scrubbing = false
        showLyrics = false
        lyricsManual = nil
        if screen == .search { searchFocus = .keys }
        move(forward: true) { [weak self] in
            self?.stack.append(Entry(screen: screen))
        }
    }

    private func back() {
        dismissKeyboard()
        if top.screen == .search && searchFocus == .results {
            searchFocus = .keys
            return
        }
        if top.screen == .nowPlaying && showLyrics {
            closeLyrics()
            return
        }
        guard stack.count > 1 else { return }
        scrubbing = false
        move(forward: false) { [weak self] in
            guard let self, self.stack.count > 1 else { return }
            self.stack.removeLast()
        }
    }

    /// The slide direction is set a frame before the change so the old screen leaves the right way.
    private func move(forward: Bool, _ change: @escaping () -> Void) {
        if goingForward == forward {
            withAnimation(.easeInOut(duration: 0.2)) { change() }
        } else {
            goingForward = forward
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.2)) { change() }
            }
        }
    }

    func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    func showToast(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_900_000_000)
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    // MARK: - Clicker

    private func tick() {
        if clicker == .haptic || clicker == .both { tickHaptic.selectionChanged(); tickHaptic.prepare() }
        if clicker == .sound || clicker == .both { AudioServicesPlaySystemSound(1104) }
    }

    private func thunk() {
        if clicker == .haptic || clicker == .both { pressHaptic.impactOccurred(intensity: 0.8); pressHaptic.prepare() }
        if clicker == .sound || clicker == .both { AudioServicesPlaySystemSound(1104) }
    }
}
