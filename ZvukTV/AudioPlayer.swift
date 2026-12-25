import AVFoundation
import Combine
import Foundation
import MediaPlayer
import UIKit

@MainActor
final class AudioPlayer: ObservableObject {
    @Published private(set) var queue: [Item] = []
    @Published private(set) var currentIndex: Int?
    @Published private(set) var currentItem: Item?
    @Published private(set) var status: PlaybackStatus = .idle
    @Published private(set) var currentQuality: StreamQuality = .flac
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var currentArtwork: UIImage?
    @Published private(set) var errorMessage: String?
    @Published private(set) var isShuffled: Bool = false
    @Published private(set) var repeatMode: RepeatMode = .off
    @Published private(set) var bitrateKbps: Int?

    private let player = AVPlayer()
    private let cleanupBox = ObserverCleanupBox()
    private var timeControlStatusObservation: NSKeyValueObservation?
    private var itemStatusObservation: NSKeyValueObservation?

    private var playbackSessionID: Int = 0
    private var didFallbackToMP3: Bool = false
    private var consecutiveFailureCount: Int = 0
    private var originalUpcoming: [Item] = []

    private var flacWatchdogTask: Task<Void, Never>?
    private var artworkTask: Task<Void, Never>?
    private var autoAdvanceTask: Task<Void, Never>?
    private var bitrateTask: Task<Void, Never>?

    var isRadio: Bool {
        currentItem?.kind == .radio
    }

    var isPlaying: Bool {
        status == .playing
    }

    var isBuffering: Bool {
        status == .buffering
    }

    var canShuffle: Bool {
        !isRadio && queue.count > 1 && currentIndex != nil
    }

    var canRepeat: Bool {
        !isRadio && currentItem != nil
    }

    var canGoNext: Bool {
        guard !isRadio, let index = currentIndex else {
            return false
        }
        if index + 1 < queue.count {
            return true
        }
        return repeatMode == .all && queue.count > 1
    }

    var canGoPrevious: Bool {
        guard !isRadio else {
            return false
        }
        return currentIndex != nil
    }

    var upcomingItems: [Item] {
        guard let index = currentIndex, index + 1 < queue.count else {
            return []
        }
        return Array(queue[(index + 1)...])
    }

    var miniPlayerStatusText: String {
        switch status {
        case .idle:
            return ""
        case .buffering:
            return "Буферизация…"
        case .playing:
            return "Играет"
        case .paused:
            return "Пауза"
        case .ended:
            return "Очередь закончилась"
        case .error:
            return "Ошибка"
        }
    }

    var backgroundPlaybackEnabled: Bool {
        if UserDefaults.standard.object(forKey: Config.backgroundPlaybackStorageKey) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: Config.backgroundPlaybackStorageKey)
    }

    private var preferFlac: Bool {
        if UserDefaults.standard.object(forKey: Config.preferFlacStorageKey) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: Config.preferFlacStorageKey)
    }

    init() {
        player.allowsExternalPlayback = true
        cleanupBox.player = player
        setupTimeObserver()
        setupTimeControlObserver()
        setupRemoteCommands()
        updateRemoteCommandsState()
    }

    func play(items: [Item], startingAt selected: Item) {
        let playableItems = items.filter(\.playable)
        guard !playableItems.isEmpty else {
            return
        }
        let targetIndex = playableItems.firstIndex(where: {
            $0.id == selected.id && $0.kind == selected.kind
        }) ?? 0

        queue = playableItems
        currentIndex = targetIndex
        consecutiveFailureCount = 0
        isShuffled = false
        originalUpcoming = []
        repeatMode = .off
        bitrateKbps = nil
        startCurrentItem(forceMP3Fallback: false)
    }

    func playRadio(_ station: Item) {
        queue = [station]
        currentIndex = 0
        consecutiveFailureCount = 0
        isShuffled = false
        originalUpcoming = []
        repeatMode = .off
        bitrateKbps = nil
        startCurrentItem(forceMP3Fallback: false)
    }

    func playItemAtQueueIndex(_ index: Int) {
        guard queue.indices.contains(index) else {
            return
        }
        currentIndex = index
        consecutiveFailureCount = 0
        startCurrentItem(forceMP3Fallback: false)
    }

    func toggleShuffle() {
        guard canShuffle, let index = currentIndex else {
            return
        }

        let prefix = Array(queue[...index])
        let remaining = index + 1 < queue.count ? Array(queue[(index + 1)...]) : []

        if !isShuffled {
            originalUpcoming = remaining
            var shuffled = remaining
            if shuffled.count > 1 {
                for i in stride(from: shuffled.count - 1, through: 1, by: -1) {
                    let j = Int.random(in: 0...i)
                    shuffled.swapAt(i, j)
                }
            }
            queue = prefix + shuffled
            isShuffled = true
        } else {
            var pool = remaining
            var restored: [Item] = []
            restored.reserveCapacity(remaining.count)

            for original in originalUpcoming {
                if let matchIndex = pool.firstIndex(where: { $0.id == original.id && $0.kind == original.kind }) {
                    restored.append(pool.remove(at: matchIndex))
                }
            }
            restored.append(contentsOf: pool)
            queue = prefix + restored
            originalUpcoming = []
            isShuffled = false
        }
        updateRemoteCommandsState()
    }

    func cycleRepeatMode() {
        guard canRepeat else {
            return
        }
        repeatMode = repeatMode.next
        updateRemoteCommandsState()
    }

    func handleScenePhaseChange(isActive: Bool) {
        if !isActive && !backgroundPlaybackEnabled && (isPlaying || isBuffering) {
            pause()
        }
    }

    func togglePlayPause() {
        guard currentItem != nil else {
            return
        }
        switch status {
        case .playing, .buffering:
            pause()
        case .paused, .idle:
            play()
        case .ended:
            if isRadio {
                startCurrentItem(forceMP3Fallback: false)
            } else {
                seek(to: 0)
                play()
            }
        case .error:
            startCurrentItem(forceMP3Fallback: false)
        }
    }

    func play() {
        guard currentItem != nil else {
            return
        }
        configureAudioSession()
        player.play()
        if player.timeControlStatus == .playing {
            status = .playing
        } else {
            status = .buffering
        }
        updateNowPlayingInfo()
    }

    func pause() {
        flacWatchdogTask?.cancel()
        autoAdvanceTask?.cancel()
        player.pause()
        status = .paused
        updateNowPlayingInfo()
    }

    func stop() {
        playbackSessionID += 1
        flacWatchdogTask?.cancel()
        artworkTask?.cancel()
        autoAdvanceTask?.cancel()
        bitrateTask?.cancel()
        itemStatusObservation?.invalidate()
        itemStatusObservation = nil
        cleanupBox.clearItemNotifications()

        player.pause()
        player.replaceCurrentItem(with: nil)

        queue = []
        currentIndex = nil
        currentItem = nil
        status = .idle
        currentTime = 0
        duration = 0
        currentArtwork = nil
        errorMessage = nil
        bitrateKbps = nil
        isShuffled = false
        originalUpcoming = []
        repeatMode = .off
        consecutiveFailureCount = 0

        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        updateRemoteCommandsState()
    }

    func next() {
        guard !isRadio, let index = currentIndex else {
            return
        }
        autoAdvanceTask?.cancel()
        if index + 1 < queue.count {
            currentIndex = index + 1
            startCurrentItem(forceMP3Fallback: false)
        } else if repeatMode == .all && !queue.isEmpty {
            currentIndex = 0
            startCurrentItem(forceMP3Fallback: false)
        } else {
            flacWatchdogTask?.cancel()
            player.pause()
            status = .ended
            updateNowPlayingInfo()
            updateRemoteCommandsState()
        }
    }

    func previous() {
        guard !isRadio, let index = currentIndex else {
            return
        }
        autoAdvanceTask?.cancel()
        if index > 0 {
            currentIndex = index - 1
            startCurrentItem(forceMP3Fallback: false)
        } else {
            seek(to: 0)
            play()
        }
    }

    func seek(by delta: TimeInterval) {
        guard !isRadio else {
            return
        }
        seek(to: currentTime + delta)
    }

    func seek(to seconds: TimeInterval) {
        guard !isRadio else {
            return
        }
        let maxTime = duration > 0 ? duration : seconds
        let clamped = max(0, min(seconds, max(0, maxTime)))
        let cmTime = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
        updateNowPlayingInfo()
    }

    private func handleTrackDidEnd() {
        guard !isRadio else {
            return
        }
        switch repeatMode {
        case .one:
            seek(to: 0)
            play()
        case .all:
            if let index = currentIndex, index + 1 < queue.count {
                currentIndex = index + 1
                startCurrentItem(forceMP3Fallback: false)
            } else if !queue.isEmpty {
                currentIndex = 0
                startCurrentItem(forceMP3Fallback: false)
            }
        case .off:
            next()
        }
    }

    private func startCurrentItem(forceMP3Fallback: Bool) {
        guard let index = currentIndex, queue.indices.contains(index) else {
            return
        }

        playbackSessionID += 1
        let sessionID = playbackSessionID

        flacWatchdogTask?.cancel()
        artworkTask?.cancel()
        autoAdvanceTask?.cancel()
        bitrateTask?.cancel()
        itemStatusObservation?.invalidate()
        itemStatusObservation = nil
        cleanupBox.clearItemNotifications()

        let item = queue[index]
        currentItem = item
        currentTime = 0
        duration = 0
        bitrateKbps = nil
        errorMessage = nil
        status = .buffering
        didFallbackToMP3 = forceMP3Fallback

        let streamURL: URL
        if item.kind == .radio {
            currentQuality = .live
            streamURL = APIClient.shared.radioURL(id: item.id)
        } else if item.kind.supportsFlac && preferFlac && !forceMP3Fallback {
            currentQuality = .flac
            streamURL = APIClient.shared.streamURL(id: item.id, quality: .flac)
        } else {
            currentQuality = .high
            streamURL = APIClient.shared.streamURL(id: item.id, quality: .high)
        }

        configureAudioSession()

        let asset = AVURLAsset(url: streamURL)
        let playerItem = AVPlayerItem(asset: asset)

        itemStatusObservation = playerItem.observe(\.status, options: [.new, .initial]) { [weak self] observedItem, _ in
            let itemStatus = observedItem.status
            Task { @MainActor [weak self] in
                guard let self, self.playbackSessionID == sessionID else {
                    return
                }
                switch itemStatus {
                case .failed:
                    self.handlePlaybackFailure()
                case .readyToPlay:
                    let rawDuration = observedItem.duration.seconds
                    if !self.isRadio && rawDuration.isFinite && !rawDuration.isNaN && rawDuration > 0 {
                        self.duration = rawDuration
                    }
                    if !self.isRadio {
                        self.loadBitrate(from: observedItem.asset, sessionID: sessionID)
                    }
                    self.updateNowPlayingInfo()
                default:
                    break
                }
            }
        }

        let endToken = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.playbackSessionID == sessionID else {
                    return
                }
                self.handleTrackDidEnd()
            }
        }

        let failedToken = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.playbackSessionID == sessionID else {
                    return
                }
                self.handlePlaybackFailure()
            }
        }

        cleanupBox.itemNotificationTokens = [endToken, failedToken]

        player.replaceCurrentItem(with: playerItem)
        player.play()

        if currentQuality == .flac && !forceMP3Fallback {
            startFlacWatchdog(sessionID: sessionID)
        }

        loadArtwork(for: item, sessionID: sessionID)
        updateNowPlayingInfo()
        updateRemoteCommandsState()
    }

    private func loadBitrate(from asset: AVAsset, sessionID: Int) {
        bitrateTask?.cancel()
        bitrateTask = Task { @MainActor [weak self] in
            do {
                let tracks = try await asset.loadTracks(withMediaType: .audio)
                guard !Task.isCancelled, let self, self.playbackSessionID == sessionID else {
                    return
                }
                guard let audioTrack = tracks.first else {
                    self.bitrateKbps = nil
                    return
                }
                let rate = try await audioTrack.load(.estimatedDataRate)
                guard !Task.isCancelled, self.playbackSessionID == sessionID else {
                    return
                }
                if rate.isFinite && !rate.isNaN && rate > 0 {
                    self.bitrateKbps = Int((Double(rate) / 1000.0).rounded())
                } else {
                    self.bitrateKbps = nil
                }
            } catch {
                guard !Task.isCancelled, let self, self.playbackSessionID == sessionID else {
                    return
                }
                self.bitrateKbps = nil
            }
        }
    }

    private func startFlacWatchdog(sessionID: Int) {
        let timeoutNanoseconds = Config.flacFallbackTimeoutSeconds * 1_000_000_000
        flacWatchdogTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: timeoutNanoseconds)
            guard !Task.isCancelled, let self, self.playbackSessionID == sessionID else {
                return
            }
            if self.currentQuality == .flac && !self.didFallbackToMP3 && self.status != .playing && self.currentTime < 0.5 {
                self.triggerFlacFallback()
            }
        }
    }

    private func triggerFlacFallback() {
        guard let item = currentItem, item.kind.supportsFlac, !didFallbackToMP3 else {
            return
        }
        startCurrentItem(forceMP3Fallback: true)
    }

    private func handlePlaybackFailure() {
        flacWatchdogTask?.cancel()
        guard let item = currentItem else {
            return
        }

        if currentQuality == .flac && item.kind.supportsFlac && !didFallbackToMP3 {
            triggerFlacFallback()
            return
        }

        let message = "Не удалось воспроизвести: \(item.title)"
        errorMessage = message
        status = .error(message)
        player.pause()
        updateNowPlayingInfo()
        updateRemoteCommandsState()

        consecutiveFailureCount += 1
        if !isRadio && canGoNext && consecutiveFailureCount < queue.count {
            let sessionID = playbackSessionID
            autoAdvanceTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard !Task.isCancelled, let self, self.playbackSessionID == sessionID else {
                    return
                }
                self.next()
            }
        }
    }

    private func loadArtwork(for item: Item, sessionID: Int) {
        guard let artworkURL = item.artworkURL else {
            currentArtwork = nil
            updateNowPlayingInfo()
            return
        }

        if let cached = ImageCache.shared.cachedImage(for: artworkURL) {
            currentArtwork = cached
            updateNowPlayingInfo()
            return
        }

        currentArtwork = nil
        artworkTask = Task { @MainActor [weak self] in
            let image = await ImageCache.shared.image(for: artworkURL)
            guard !Task.isCancelled, let self, self.playbackSessionID == sessionID else {
                return
            }
            self.currentArtwork = image
            self.updateNowPlayingInfo()
        }
    }

    private func configureAudioSession() {
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.playback, mode: .default)
            try audioSession.setActive(true)
        } catch {
            // Audio session activation failure is non-fatal for starting UI state;
            // AVPlayer item status observer will report playback failure if it occurs.
        }
    }

    private func setupTimeObserver() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        cleanupBox.timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self, let item = self.player.currentItem else {
                    return
                }
                if !self.isRadio {
                    let seconds = time.seconds
                    if seconds.isFinite && !seconds.isNaN && seconds >= 0 {
                        self.currentTime = seconds
                        if seconds > 0.2 {
                            self.flacWatchdogTask?.cancel()
                            self.consecutiveFailureCount = 0
                        }
                    }
                    let rawDuration = item.duration.seconds
                    if rawDuration.isFinite && !rawDuration.isNaN && rawDuration > 0 {
                        self.duration = rawDuration
                    }
                    self.updateNowPlayingElapsedTime()
                }
            }
        }
    }

    private func setupTimeControlObserver() {
        timeControlStatusObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] observedPlayer, _ in
            let controlStatus = observedPlayer.timeControlStatus
            Task { @MainActor [weak self] in
                guard let self, self.currentItem != nil else {
                    return
                }
                if case .error = self.status {
                    return
                }
                if self.status == .ended && controlStatus == .paused {
                    return
                }
                switch controlStatus {
                case .playing:
                    self.status = .playing
                    self.flacWatchdogTask?.cancel()
                    self.consecutiveFailureCount = 0
                case .waitingToPlayAtSpecifiedRate:
                    self.status = .buffering
                case .paused:
                    self.status = .paused
                @unknown default:
                    break
                }
                self.updateNowPlayingInfo()
            }
        }
    }

    private func setupRemoteCommands() {
        let commandCenter = MPRemoteCommandCenter.shared()

        let playTarget = commandCenter.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.play()
            }
            return .success
        }

        let pauseTarget = commandCenter.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.pause()
            }
            return .success
        }

        let toggleTarget = commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.togglePlayPause()
            }
            return .success
        }

        let nextTarget = commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.next()
            }
            return .success
        }

        let previousTarget = commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.previous()
            }
            return .success
        }

        let positionTarget = commandCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let positionEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let targetTime = positionEvent.positionTime
            Task { @MainActor [weak self] in
                self?.seek(to: targetTime)
            }
            return .success
        }

        cleanupBox.remoteCommandTargets = [
            (commandCenter.playCommand, playTarget),
            (commandCenter.pauseCommand, pauseTarget),
            (commandCenter.togglePlayPauseCommand, toggleTarget),
            (commandCenter.nextTrackCommand, nextTarget),
            (commandCenter.previousTrackCommand, previousTarget),
            (commandCenter.changePlaybackPositionCommand, positionTarget)
        ]
    }

    private func updateRemoteCommandsState() {
        let commandCenter = MPRemoteCommandCenter.shared()
        let hasItem = currentItem != nil
        commandCenter.playCommand.isEnabled = hasItem
        commandCenter.pauseCommand.isEnabled = hasItem
        commandCenter.togglePlayPauseCommand.isEnabled = hasItem
        commandCenter.nextTrackCommand.isEnabled = canGoNext
        commandCenter.previousTrackCommand.isEnabled = canGoPrevious
        commandCenter.changePlaybackPositionCommand.isEnabled = hasItem && !isRadio
    }

    private func updateNowPlayingInfo() {
        guard let item = currentItem else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: item.title,
            MPMediaItemPropertyArtist: item.subtitle,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyIsLiveStream: isRadio
        ]

        if !isRadio {
            if duration.isFinite && !duration.isNaN && duration > 0 {
                info[MPMediaItemPropertyPlaybackDuration] = duration
            }
            if currentTime.isFinite && !currentTime.isNaN && currentTime >= 0 {
                info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
            }
        }

        if let artworkImage = currentArtwork {
            let imageSize = artworkImage.size
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: imageSize) { _ in
                artworkImage
            }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func updateNowPlayingElapsedTime() {
        guard !isRadio, var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else {
            return
        }
        if currentTime.isFinite && !currentTime.isNaN && currentTime >= 0 {
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        }
        if duration.isFinite && !duration.isNaN && duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

private final class ObserverCleanupBox: @unchecked Sendable {
    weak var player: AVPlayer?
    var timeObserverToken: Any?
    var itemNotificationTokens: [NSObjectProtocol] = []
    var remoteCommandTargets: [(MPRemoteCommand, Any)] = []

    func clearItemNotifications() {
        let center = NotificationCenter.default
        for token in itemNotificationTokens {
            center.removeObserver(token)
        }
        itemNotificationTokens.removeAll()
    }

    deinit {
        if let player, let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        clearItemNotifications()
        for (command, target) in remoteCommandTargets {
            command.removeTarget(target)
        }
        remoteCommandTargets.removeAll()
    }
}
