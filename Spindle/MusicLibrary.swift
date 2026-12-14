import Foundation
import MediaPlayer
import UIKit

struct Song: Identifiable {
    let id: UInt64
    let item: MPMediaItem
    let title: String
    let artist: String
    let album: String
    let duration: Double
    let track: Int
    let albumID: UInt64

    init(_ item: MPMediaItem) {
        self.item = item
        id = item.persistentID
        title = Song.clean(item.title, "Unknown Song")
        artist = Song.clean(item.artist ?? item.albumArtist, "Unknown Artist")
        album = Song.clean(item.albumTitle, "Unknown Album")
        duration = item.playbackDuration
        track = item.albumTrackNumber
        albumID = item.albumPersistentID
    }

    private static func clean(_ s: String?, _ fallback: String) -> String {
        guard let s, !s.trimmingCharacters(in: .whitespaces).isEmpty else { return fallback }
        return s
    }
}

struct Album: Identifiable {
    let id: UInt64
    let title: String
    let artist: String
    let songs: [Song]
}

struct Playlist {
    let name: String
    let songs: [Song]
}

/// Reads the user's Apple Music library (songs added to Library, downloaded or not).
@MainActor
final class MusicLibrary: ObservableObject {
    enum Access { case unknown, authorized, denied }

    @Published private(set) var access: Access
    @Published private(set) var songs: [Song] = []
    @Published private(set) var playlists: [Playlist] = []
    @Published private(set) var artists: [String] = []
    @Published private(set) var albums: [Album] = []
    @Published private(set) var coverArt: UIImage?
    @Published private(set) var isLoading = false

    private var observer: NSObjectProtocol?
    private let artCache = NSCache<NSNumber, UIImage>()

    init() {
        access = MusicLibrary.map(MPMediaLibrary.authorizationStatus())
        if access == .authorized { startWatching(); load() }
    }

    nonisolated private static func map(_ s: MPMediaLibraryAuthorizationStatus) -> Access {
        switch s {
        case .authorized: return .authorized
        case .notDetermined: return .unknown
        default: return .denied
        }
    }

    func requestAccess() {
        MPMediaLibrary.requestAuthorization { status in
            let mapped = MusicLibrary.map(status)
            Task { @MainActor in
                self.access = mapped
                if mapped == .authorized {
                    self.startWatching()
                    self.load()
                }
            }
        }
    }

    private func startWatching() {
        guard observer == nil else { return }
        MPMediaLibrary.default().beginGeneratingLibraryChangeNotifications()
        observer = NotificationCenter.default.addObserver(forName: .MPMediaLibraryDidChange, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.load() }
        }
    }

    func load() {
        guard !isLoading else { return }
        isLoading = true
        Task.detached(priority: .userInitiated) {
            let items = MPMediaQuery.songs().items ?? []
            var all = items.map(Song.init)
            all.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
            let byID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

            let lists = (MPMediaQuery.playlists().collections as? [MPMediaPlaylist]) ?? []
            let playlists: [Playlist] = lists.compactMap { pl in
                let s = pl.items.compactMap { byID[$0.persistentID] }
                guard !s.isEmpty else { return nil }
                return Playlist(name: pl.name ?? "Playlist", songs: s)
            }
            let artists = Array(Set(all.map(\.artist))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }

            var grouped: [UInt64: [Song]] = [:]
            for song in all { grouped[song.albumID, default: []].append(song) }
            let albums: [Album] = grouped.map { id, list in
                let sorted = list.sorted { a, b in
                    if a.track != b.track, a.track > 0, b.track > 0 { return a.track < b.track }
                    return a.title.localizedStandardCompare(b.title) == .orderedAscending
                }
                let first = sorted[0]
                let artist = first.item.albumArtist.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 } ?? first.artist
                return Album(id: id, title: first.album, artist: artist, songs: sorted)
            }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }

            var cover: UIImage?
            for song in all.prefix(60) {
                if let img = song.item.artwork?.image(at: CGSize(width: 400, height: 400)) { cover = img; break }
            }

            let finalSongs = all
            let finalCover = cover
            await MainActor.run {
                self.songs = finalSongs
                self.playlists = playlists
                self.artists = artists
                self.albums = albums
                self.artCache.removeAllObjects()
                self.coverArt = finalCover
                self.isLoading = false
            }
        }
    }

    // MARK: - Browsing

    /// Cover art for Cover Flow, cached per album so spinning stays smooth.
    func artwork(for art: CoverArt) -> UIImage? {
        let id: UInt64
        let items: [MPMediaItem]
        switch art {
        case .song(let song): id = song.albumID; items = [song.item]
        case .album(let album): id = album.id; items = album.songs.prefix(4).map(\.item)
        case .blank: return nil
        }
        let key = NSNumber(value: id)
        if let img = artCache.object(forKey: key) { return img }
        for item in items {
            if let img = item.artwork?.image(at: CGSize(width: 300, height: 300)) {
                artCache.setObject(img, forKey: key)
                return img
            }
        }
        return nil
    }

    func albums(by artist: String?) -> [String] {
        let source = artist.map { name in songs.filter { $0.artist == name } } ?? songs
        return Array(Set(source.map(\.album))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func songs(artist: String?, album: String?) -> [Song] {
        var list = songs
        if let artist { list = list.filter { $0.artist == artist } }
        if let album {
            list = list.filter { $0.album == album }
            list.sort { a, b in
                if a.track != b.track, a.track > 0, b.track > 0 { return a.track < b.track }
                return a.title.localizedStandardCompare(b.title) == .orderedAscending
            }
        }
        return list
    }

    func search(_ query: String) -> [Song] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        return songs.filter {
            $0.title.localizedCaseInsensitiveContains(q) ||
            $0.artist.localizedCaseInsensitiveContains(q) ||
            $0.album.localizedCaseInsensitiveContains(q)
        }
    }
}
