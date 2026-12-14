import Foundation
import MediaPlayer

struct LyricLine: Identifiable {
    let id: Int
    let time: Double?
    let text: String
}

enum LyricsState: Equatable {
    case idle, loading, synced, plain, instrumental, missing, failed
}

/// Finds lyrics for the playing song. Apple doesn't let apps read Apple Music's own lyrics,
/// so timed lyrics come from LRCLIB (lrclib.net, free and open). Only the song's title,
/// artist, album and length are sent. Lyrics stored in the song file are the fallback.
@MainActor
final class LyricsStore: ObservableObject {
    @Published private(set) var state: LyricsState = .idle
    @Published private(set) var lines: [LyricLine] = []

    private var songID: UInt64?
    private var cache: [UInt64: (LyricsState, [LyricLine])] = [:]
    private var task: Task<Void, Never>?

    func load(_ song: Song) {
        if songID == song.id, state != .failed, state != .idle { return }
        songID = song.id
        task?.cancel()
        if let hit = cache[song.id] {
            state = hit.0
            lines = hit.1
            return
        }
        state = .loading
        lines = []
        let id = song.id
        let title = song.title
        let artist = song.artist
        let album = song.album
        let duration = song.duration
        let embedded = song.item.lyrics
        task = Task { [weak self] in
            var result = await LyricsStore.fetch(title: title, artist: artist, album: album, duration: duration)
            guard !Task.isCancelled, let self, self.songID == id else { return }
            if result == nil || result?.0 == LyricsState.missing,
               let embedded, !embedded.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                result = (.plain, LyricsStore.plainLines(embedded))
            }
            let outcome = result ?? (.failed, [])
            if outcome.0 != .failed { self.cache[id] = outcome }
            self.state = outcome.0
            self.lines = outcome.1
        }
    }

    // MARK: - LRCLIB

    private struct Record: Decodable {
        let duration: Double?
        let instrumental: Bool?
        let plainLyrics: String?
        let syncedLyrics: String?
    }

    /// nil means the internet request failed.
    nonisolated private static func fetch(title: String, artist: String, album: String, duration: Double) async -> (LyricsState, [LyricLine])? {
        // 1. Exact match on title, artist, album and length.
        var get = URLComponents(string: "https://lrclib.net/api/get")!
        get.queryItems = [
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "album_name", value: album),
            URLQueryItem(name: "duration", value: String(Int(duration.rounded())))
        ]
        do {
            let (data, status) = try await request(get.url!)
            if status == 200, let record = try? JSONDecoder().decode(Record.self, from: data) {
                let parsed = parse(record)
                if parsed.0 != .missing { return parsed }
            }
        } catch {
            return nil
        }

        // 2. Looser search with a cleaned-up title, matched on length (within 5 seconds).
        var search = URLComponents(string: "https://lrclib.net/api/search")!
        search.queryItems = [
            URLQueryItem(name: "track_name", value: clean(title)),
            URLQueryItem(name: "artist_name", value: primaryArtist(artist))
        ]
        do {
            let (data, status) = try await request(search.url!)
            guard status == 200, let records = try? JSONDecoder().decode([Record].self, from: data) else { return (.missing, []) }
            let close = records.filter { abs(($0.duration ?? -100) - duration) <= 5 }
            let best = close.first { !($0.syncedLyrics ?? "").isEmpty } ?? close.first
            guard let best else { return (.missing, []) }
            return parse(best)
        } catch {
            return nil
        }
    }

    nonisolated private static func request(_ url: URL) async throws -> (Data, Int) {
        var req = URLRequest(url: url, timeoutInterval: 12)
        req.setValue("Spindle (https://github.com/Chitraaksh73/Spindle)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: req)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    nonisolated private static func parse(_ r: Record) -> (LyricsState, [LyricLine]) {
        if r.instrumental == true { return (.instrumental, []) }
        if let synced = r.syncedLyrics, !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let lines = parseLRC(synced)
            if !lines.isEmpty { return (.synced, lines) }
        }
        if let plain = r.plainLyrics, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return (.plain, plainLines(plain))
        }
        return (.missing, [])
    }

    /// "[01:23.45] words" → time 83.45, text "words". A line can carry several timestamps.
    nonisolated static func parseLRC(_ text: String) -> [LyricLine] {
        guard let tag = try? NSRegularExpression(pattern: "\\[(\\d+):(\\d+(?:\\.\\d+)?)\\]") else { return [] }
        var timed: [(Double, String)] = []
        for raw in text.components(separatedBy: .newlines) {
            let ns = raw as NSString
            let matches = tag.matches(in: raw, range: NSRange(location: 0, length: ns.length))
            guard let last = matches.last else { continue }
            let words = ns.substring(from: last.range.location + last.range.length).trimmingCharacters(in: .whitespaces)
            for m in matches {
                let min = Double(ns.substring(with: m.range(at: 1))) ?? 0
                let sec = Double(ns.substring(with: m.range(at: 2))) ?? 0
                timed.append((min * 60 + sec, words.isEmpty ? "♪" : words))
            }
        }
        timed.sort { $0.0 < $1.0 }
        return timed.enumerated().map { LyricLine(id: $0.offset, time: $0.element.0, text: $0.element.1) }
    }

    nonisolated static func plainLines(_ text: String) -> [LyricLine] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .enumerated()
            .map { LyricLine(id: $0.offset, time: nil, text: $0.element) }
    }

    /// "Song (feat. X) - Remastered 2011" → "Song"
    nonisolated private static func clean(_ title: String) -> String {
        var t = title
        for open in ["(", "[", " - "] {
            if let r = t.range(of: open), r.lowerBound > t.startIndex { t = String(t[..<r.lowerBound]) }
        }
        return t.trimmingCharacters(in: .whitespaces)
    }

    nonisolated private static func primaryArtist(_ artist: String) -> String {
        var a = artist
        for sep in [" & ", ", ", " feat", " ft.", " x "] {
            if let r = a.range(of: sep, options: .caseInsensitive), r.lowerBound > a.startIndex { a = String(a[..<r.lowerBound]) }
        }
        return a.trimmingCharacters(in: .whitespaces)
    }
}
