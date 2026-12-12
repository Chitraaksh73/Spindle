import Foundation
import MediaPlayer
import AVFoundation
import UIKit

enum RepeatMode: String, CaseIterable {
    case off, one, all

    var title: String {
        switch self {
        case .off: return "Off"
        case .one: return "One"
        case .all: return "All"
        }
    }

    var next: RepeatMode {
        switch self {
        case .off: return .one
        case .one: return .all
        case .all: return .off
        }
    }

    var system: MPMusicRepeatMode {
        switch self {
        case .off: return .none
        case .one: return .one
        case .all: return .all
        }
    }
}

/// Plays through Apple Music's own engine, so streaming, downloads, background playback,
/// AirPods and the lock screen all work like the Music app.
@MainActor
final class PodPlayer: ObservableObject {
    private let mp = MPMusicPlayerController.applicationQueuePlayer

    @Published private(set) var queue: [Song] = []
    @Published private(set) var index = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var artwork: UIImage?

    @Published var shuffle: Bool {
        didSet { UserDefaults.standard.set(shuffle, forKey: "spindle.shuffle") }
    }
    @Published var repeatMode: RepeatMode {
        didSet {
            UserDefaults.standard.set(repeatMode.rawValue, forKey: "spindle.repeat")
            mp.repeatMode = repeatMode.system
        }
    }

    var current: Song? { queue.indices.contains(index) ? queue[index] : nil }
    var duration: Double { current?.duration ?? 0 }
    var currentTime: Double {
        let t = mp.currentPlaybackTime
        return t.isFinite ? max(0, t) : 0
    }

    private var observers: [NSObjectProtocol] = []

    init() {
        let d = UserDefaults.standard
        shuffle = d.bool(forKey: "spindle.shuffle")
        repeatMode = RepeatMode(rawValue: d.string(forKey: "spindle.repeat") ?? "") ?? .off
        mp.shuffleMode = .off            // Spindle shuffles the queue itself
        mp.repeatMode = repeatMode.system
        mp.beginGeneratingPlaybackNotifications()

        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: .MPMusicPlayerControllerNowPlayingItemDidChange, object: mp, queue: .main) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.sync() }
        })
        observers.append(nc.addObserver(forName: .MPMusicPlayerControllerPlaybackStateDidChange, object: mp, queue: .main) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.isPlaying = self.mp.playbackState == .playing }
        })
    }

    func play(_ songs: [Song], startAt start: Int) {
        guard songs.indices.contains(start) else { return }
        var list = songs
        var first = start
        if shuffle {
            let chosen = list.remove(at: start)
            list = [chosen] + list.shuffled()
            first = 0
        }
        load(list, startAt: first)
    }

    func shuffleAll(_ songs: [Song]) {
        guard !songs.isEmpty else { return }
        load(songs.shuffled(), startAt: 0)
    }

    private func load(_ list: [Song], startAt first: Int) {
        queue = list
        index = first
        let descriptor = MPMusicPlayerMediaItemQueueDescriptor(itemCollection: MPMediaItemCollection(items: list.map(\.item)))
        descriptor.startItem = list[first].item
        mp.setQueue(with: descriptor)
        mp.play()
        isPlaying = true
        loadArtwork()
    }

    func togglePlayPause() {
        guard current != nil else { return }
        if mp.playbackState == .playing { mp.pause() } else { mp.play() }
    }

    func next() {
        guard current != nil else { return }
        mp.skipToNextItem()
    }

    func previous() {
        guard current != nil else { return }
        if currentTime > 3 || index == 0 { mp.skipToBeginning() } else { mp.skipToPreviousItem() }
    }

    func seek(to time: Double) {
        guard current != nil else { return }
        mp.currentPlaybackTime = max(0, min(time, max(0, duration - 0.5)))
    }

    func seek(by delta: Double) { seek(to: currentTime + delta) }

    private func sync() {
        let i = mp.indexOfNowPlayingItem
        if i != NSNotFound, queue.indices.contains(i) {
            index = i
        } else if let item = mp.nowPlayingItem, let j = queue.firstIndex(where: { $0.id == item.persistentID }) {
            index = j
        }
        isPlaying = mp.playbackState == .playing
        loadArtwork()
    }

    private func loadArtwork() {
        artwork = current?.item.artwork?.image(at: CGSize(width: 600, height: 600))
    }
}

/// Drives the iPhone's real volume from the click wheel (no system HUD while Spindle is open).
@MainActor
final class SystemVolume: ObservableObject {
    @Published private(set) var level: Float
    let view = MPVolumeView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
    private var kvo: NSKeyValueObservation?

    init() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)
        level = session.outputVolume
        kvo = session.observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let self, let v = change.newValue else { return }
            Task { @MainActor in self.level = v }
        }
    }

    func set(_ value: Float) {
        let v = max(0, min(1, value))
        level = v
        if let slider = SystemVolume.findSlider(in: view) {
            slider.setValue(v, animated: false)
            slider.sendActions(for: .valueChanged)
        }
    }

    private static func findSlider(in view: UIView) -> UISlider? {
        for sub in view.subviews {
            if let s = sub as? UISlider { return s }
            if let s = findSlider(in: sub) { return s }
        }
        return nil
    }
}
