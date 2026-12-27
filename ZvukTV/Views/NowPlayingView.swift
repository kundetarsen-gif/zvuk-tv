import SwiftUI

enum NowPlayingTab: String, CaseIterable, Identifiable {
    case track
    case lyrics
    case queue

    var id: String { rawValue }

    var title: String {
        switch self {
        case .track:
            return "О ТРЕКЕ"
        case .lyrics:
            return "СЛОВА"
        case .queue:
            return "ОЧЕРЕДЬ"
        }
    }
}

struct NowPlayingView: View {
    @EnvironmentObject private var player: AudioPlayer
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: NowPlayingTab
    @State private var lyricsLines: [LyricLine] = []
    @State private var lyricsLoadedTrackID: String?
    @State private var lyricsState: LyricsLoadState = .idle
    @State private var itemForPlaylistSheet: Item?
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?

    private let onPlaylistsChanged: () -> Void

    private enum LyricsLoadState: Equatable {
        case idle
        case loading
        case loaded
        case unavailable
        case empty
        case failed
    }

    private enum ControlFocus: Hashable {
        case scrubber
        case playPause
        case shuffle
    }

    @FocusState private var focusedControl: ControlFocus?

    private let segmentCount = 48

    init(initialTab: NowPlayingTab = .track, onPlaylistsChanged: @escaping () -> Void = {}) {
        _selectedTab = State(initialValue: initialTab)
        self.onPlaylistsChanged = onPlaylistsChanged
    }

    var body: some View {
        ZStack {
            blurredBackground

            if let item = player.currentItem {
                VStack(spacing: 0) {
                    headerBar
                        .padding(.horizontal, 64)
                        .padding(.top, 36)

                    centerContent(item: item)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.horizontal, 64)

                    bottomControls
                        .padding(.horizontal, 64)
                        .padding(.bottom, 32)
                }
            } else {
                VStack(spacing: 28) {
                    EmptyStateView(
                        systemImage: "music.note",
                        title: "Ничего не играет"
                    )
                    Button {
                        dismiss()
                    } label: {
                        Text("Закрыть")
                            .font(.system(size: 24, weight: .semibold))
                            .padding(.horizontal, 36)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(TVPillButtonStyle(isPrimary: true))
                }
            }
        }
        .onAppear {
            focusedControl = .playPause
        }
        .onPlayPauseCommand {
            player.togglePlayPause()
        }
        .onExitCommand {
            dismiss()
        }
        .task(id: lyricsTaskID) {
            await loadLyricsIfNeeded()
        }
        .onDisappear {
            toastTask?.cancel()
        }
        .fullScreenCover(item: $itemForPlaylistSheet) { selectedItem in
            AddToPlaylistSheet(
                item: selectedItem,
                onAdded: { playlistName in
                    itemForPlaylistSheet = nil
                    onPlaylistsChanged()
                    showToast("Добавлено в «\(playlistName)»")
                },
                onCancel: {
                    itemForPlaylistSheet = nil
                }
            )
        }
    }

    private var lyricsTaskID: String {
        "\(selectedTab.rawValue)|\(player.currentItem?.kind.rawValue ?? "")|\(player.currentItem?.id ?? "")"
    }

    private var blurredBackground: some View {
        ZStack {
            Color.black

            if let artwork = player.currentArtwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 60)
                    .opacity(0.55)
            } else if let item = player.currentItem {
                GeneratedCoverView(
                    seed: item.kind == .radio ? item.id : "\(item.id)|\(item.title)",
                    title: "",
                    size: 900,
                    cornerRadius: 0,
                    customColorHex: item.kind == .radio ? item.color : nil,
                    showBrandMark: false
                )
                .blur(radius: 60)
                .opacity(0.55)
            }

            LinearGradient(
                colors: [
                    Color.black.opacity(0.35),
                    Color.black.opacity(0.55),
                    Color.black.opacity(0.88)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }

    private var headerBar: some View {
        ZStack {
            HStack(spacing: 12) {
                ForEach(NowPlayingTab.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        Text(tab.title)
                            .font(.system(size: 19, weight: .bold))
                            .tracking(0.8)
                            .padding(.horizontal, 26)
                            .padding(.vertical, 11)
                    }
                    .buttonStyle(TabCapsuleButtonStyle(isSelected: selectedTab == tab))
                }
            }

            HStack {
                Spacer(minLength: 0)
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 24, weight: .semibold))
                }
                .buttonStyle(TVIconButtonStyle(size: 56))
            }
        }
    }

    @ViewBuilder
    private func centerContent(item: Item) -> some View {
        switch selectedTab {
        case .track:
            trackInfoTab(item: item)
        case .lyrics:
            lyricsTab
        case .queue:
            queueTab
        }
    }

    private func trackInfoTab(item: Item) -> some View {
        VStack(spacing: 18) {
            Spacer(minLength: 8)

            Button {
                player.togglePlayPause()
            } label: {
                VStack(spacing: 22) {
                    CoverImageView(item: item, size: 460, cornerRadius: 12)
                        .shadow(color: Color.black.opacity(0.6), radius: 36, x: 0, y: 18)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title)
                            .font(.system(size: 36, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        if !item.subtitle.isEmpty {
                            Text(item.subtitle)
                                .font(.system(size: 24, weight: .regular))
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(1)
                        } else if player.isRadio {
                            Text("Радиостанция")
                                .font(.system(size: 24, weight: .regular))
                                .foregroundStyle(AppTheme.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(width: 460, alignment: .leading)
                }
                .padding(10)
            }
            .buttonStyle(TVPlainFocusButtonStyle(cornerRadius: 18))
            .playlistItemContextMenu(
                item: item,
                onAddToPlaylist: {
                    itemForPlaylistSheet = item
                }
            )

            VStack(alignment: .leading, spacing: 6) {
                if !player.isRadio {
                    HStack(spacing: 14) {
                        Button {
                            itemForPlaylistSheet = item
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus.circle")
                                    .font(.system(size: 19, weight: .semibold))
                                Text("В плейлист")
                                    .font(.system(size: 19, weight: .semibold))
                            }
                            .padding(.horizontal, 22)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(TVPillButtonStyle())

                        if let toastMessage {
                            Text(toastMessage)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(AppTheme.accent)
                                .lineLimit(1)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(AppTheme.accent.opacity(0.16))
                                .clipShape(Capsule())
                        }
                    }
                }

                if player.isBuffering {
                    HStack(spacing: 10) {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text("Буферизация…")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .padding(.top, 4)
                }

                if let errorMessage = player.errorMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 18))
                        Text(errorMessage)
                            .font(.system(size: 18, weight: .medium))
                            .lineLimit(2)
                    }
                    .foregroundStyle(Color(hex: 0xFFB4AB))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(AppTheme.badgeLive.opacity(0.24))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.top, 6)
                }
            }
            .frame(width: 460, alignment: .leading)

            Spacer(minLength: 8)
        }
    }

    private var activeLyricLineID: Int? {
        var matchedID: Int?
        let current = player.currentTime + 0.15
        for line in lyricsLines where !line.isSpacer {
            if let time = line.time {
                if time <= current {
                    matchedID = line.id
                } else {
                    break
                }
            }
        }
        return matchedID
    }

    private var lyricsTab: some View {
        Group {
            switch lyricsState {
            case .idle, .loading:
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.3)
                    Text("Загрузка текста…")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            case .unavailable:
                Text("Текст недоступен")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            case .empty:
                Text("Текста нет")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            case .failed:
                VStack(spacing: 24) {
                    Text("Не удалось загрузить текст")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(Color.white)
                    Button {
                        lyricsLoadedTrackID = nil
                        Task { await loadLyricsIfNeeded(force: true) }
                    } label: {
                        Text("Повторить")
                            .font(.system(size: 22, weight: .semibold))
                            .padding(.horizontal, 32)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(TVPillButtonStyle(isPrimary: true))
                }
            case .loaded:
                let activeID = activeLyricLineID
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 20) {
                            Spacer(minLength: 40)
                            ForEach(lyricsLines) { line in
                                if line.isSpacer {
                                    Color.clear
                                        .frame(height: 18)
                                        .id(line.id)
                                } else {
                                    let isActive = activeID == line.id
                                    Text(line.text)
                                        .font(.system(size: isActive ? 34 : 30, weight: isActive ? .bold : .medium))
                                        .foregroundStyle(isActive ? Color.white : Color.white.opacity(0.45))
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: 1120)
                                        .scaleEffect(isActive ? 1.03 : 1.0)
                                        .animation(.easeInOut(duration: 0.25), value: isActive)
                                        .id(line.id)
                                }
                            }
                            Spacer(minLength: 40)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                    }
                    .onChange(of: activeID) { _, newID in
                        guard let newID else {
                            return
                        }
                        withAnimation(.easeInOut(duration: 0.35)) {
                            proxy.scrollTo(newID, anchor: .center)
                        }
                    }
                    .onAppear {
                        if let activeID {
                            proxy.scrollTo(activeID, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 16)
    }

    private var queueTab: some View {
        Group {
            if player.isRadio {
                Text("Очередь недоступна для радио")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            } else if player.queue.isEmpty {
                Text("Очередь пуста")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .center, spacing: 18) {
                        Text("Далее")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(Color.white)

                        if let index = player.currentIndex {
                            Text("\(index + 1) из \(player.queue.count)")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary)
                                .monospacedDigit()
                        }

                        if player.isShuffled {
                            HStack(spacing: 6) {
                                Image(systemName: "shuffle")
                                    .font(.system(size: 15, weight: .bold))
                                Text("Рулетка")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .foregroundStyle(AppTheme.accent)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(AppTheme.accent.opacity(0.16))
                            .clipShape(Capsule())
                        }

                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: 1120)

                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVStack(spacing: 8) {
                                ForEach(Array(player.queue.enumerated()), id: \.offset) { queueIndex, queueItem in
                                    let isCurrent = queueIndex == player.currentIndex
                                    TrackRowView(
                                        indexNumber: queueIndex + 1,
                                        item: queueItem,
                                        isCurrent: isCurrent,
                                        isPlaying: isCurrent && player.isPlaying,
                                        showGreenDotForCurrent: true
                                    ) {
                                        player.playItemAtQueueIndex(queueIndex)
                                    }
                                    .playlistItemContextMenu(
                                        item: queueItem,
                                        onAddToPlaylist: {
                                            itemForPlaylistSheet = queueItem
                                        }
                                    )
                                    .id(queueIndex)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                        .frame(maxWidth: 1120)
                        .onAppear {
                            if let currentIndex = player.currentIndex {
                                proxy.scrollTo(currentIndex, anchor: .center)
                            }
                        }
                    }
                }
                .padding(.vertical, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var bottomControls: some View {
        VStack(spacing: 16) {
            if player.isRadio {
                HStack(spacing: 10) {
                    Circle()
                        .fill(AppTheme.badgeLive)
                        .frame(width: 12, height: 12)
                    Text("ПРЯМОЙ ЭФИР")
                        .font(.system(size: 20, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(Color.white)
                }
                .frame(height: 44)
            } else {
                segmentedProgressBar
            }

            ZStack {
                HStack(spacing: 28) {
                    Button {
                        player.cycleRepeatMode()
                    } label: {
                        Image(systemName: player.repeatMode.systemImage)
                            .font(.system(size: 28, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 64, isActive: player.repeatMode.isActive))
                    .disabled(!player.canRepeat)

                    Button {
                        player.previous()
                    } label: {
                        Image(systemName: "backward.end.fill")
                            .font(.system(size: 32, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 68))
                    .disabled(!player.canGoPrevious)

                    Button {
                        player.togglePlayPause()
                    } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 38, weight: .bold))
                            .offset(x: player.isPlaying ? 0 : 2.5)
                    }
                    .buttonStyle(TVIconButtonStyle(size: 96, isPrimary: true))
                    .focused($focusedControl, equals: .playPause)

                    Button {
                        player.next()
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 32, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 68))
                    .disabled(!player.canGoNext)

                    Button {
                        player.toggleShuffle()
                    } label: {
                        Image(systemName: "shuffle")
                            .font(.system(size: 28, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 64, isActive: player.isShuffled))
                    .disabled(!player.canShuffle)
                    .focused($focusedControl, equals: .shuffle)
                }

                HStack(spacing: 14) {
                    Spacer(minLength: 0)
                    QualityBitrateView(
                        quality: player.currentQuality,
                        bitrateKbps: player.bitrateKbps
                    )
                    if !player.isRadio, let item = player.currentItem, item.playable {
                        Menu {
                            Button {
                                itemForPlaylistSheet = item
                            } label: {
                                Label("Добавить в плейлист…", systemImage: "plus.circle")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(Color.white)
                                .frame(width: 48, height: 48)
                        }
                    }
                }
            }

            VStack(spacing: 6) {
                Text(focusedControl == .shuffle ? "Рулетка (перемешать очередь)" : " ")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(AppTheme.accent)
                    .frame(height: 22)

                Text("▶⏸ — плей/пауза · ◀▶ — ±15 с · Menu — назад")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.85))
            }
        }
    }

    private var progressFraction: Double {
        guard player.duration > 0, player.currentTime.isFinite else {
            return 0
        }
        return min(1, max(0, player.currentTime / player.duration))
    }

    private var filledSegmentCount: Int {
        Int((progressFraction * Double(segmentCount)).rounded(.down))
    }

    private var segmentedProgressBar: some View {
        Button {
            player.togglePlayPause()
        } label: {
            VStack(spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(0..<segmentCount, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(index < filledSegmentCount ? Color.white : Color.white.opacity(0.25))
                            .frame(width: 6, height: 10)
                    }
                }

                HStack {
                    Text(formatDuration(player.currentTime))
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.8))
                        .monospacedDigit()
                    Spacer(minLength: 0)
                    Text(formatRemainingDuration(current: player.currentTime, total: player.duration))
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.8))
                        .monospacedDigit()
                }
                .frame(width: CGFloat(segmentCount) * 6 + CGFloat(segmentCount - 1) * 4)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .buttonStyle(TVScrubberButtonStyle())
        .focused($focusedControl, equals: .scrubber)
        .onMoveCommand { direction in
            switch direction {
            case .left:
                player.seek(by: -15)
            case .right:
                player.seek(by: 15)
            default:
                break
            }
        }
    }

    private func loadLyricsIfNeeded(force: Bool = false) async {
        guard selectedTab == .lyrics else {
            return
        }
        guard let item = player.currentItem, item.kind == .track else {
            lyricsLines = []
            lyricsLoadedTrackID = nil
            lyricsState = .unavailable
            return
        }
        if !force && lyricsLoadedTrackID == item.id && (lyricsState == .loaded || lyricsState == .empty) {
            return
        }

        lyricsState = .loading
        lyricsLines = []
        lyricsLoadedTrackID = item.id
        let targetID = item.id

        do {
            let result = try await APIClient.shared.fetchLyrics(id: targetID)
            guard !Task.isCancelled, player.currentItem?.id == targetID else {
                return
            }
            guard let rawLyrics = result?.lyrics,
                  !rawLyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                lyricsLines = []
                lyricsState = .empty
                return
            }
            let parsed = parseLyrics(rawLyrics)
            if parsed.isEmpty {
                lyricsLines = []
                lyricsState = .empty
            } else {
                lyricsLines = parsed
                lyricsState = .loaded
            }
        } catch is CancellationError {
            return
        } catch {
            guard player.currentItem?.id == targetID else {
                return
            }
            lyricsState = .failed
        }
    }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if !Task.isCancelled {
                toastMessage = nil
            }
        }
    }
}

private struct TabCapsuleButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        TabCapsuleButtonStyleBody(configuration: configuration, isSelected: isSelected)
    }
}

private struct TabCapsuleButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .foregroundStyle(isSelected || isFocused ? Color.black : Color.white.opacity(0.78))
            .background(
                Capsule()
                    .fill(isSelected ? Color.white : (isFocused ? Color.white.opacity(0.9) : Color.white.opacity(0.12)))
            )
            .overlay(
                Capsule()
                    .stroke(isFocused ? Color.white : Color.clear, lineWidth: 2.5)
            )
            .scaleEffect(isFocused ? 1.06 : 1.0)
            .animation(.easeInOut(duration: 0.14), value: isFocused)
    }
}

private struct TVScrubberButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TVScrubberButtonStyleBody(configuration: configuration)
    }
}

private struct TVScrubberButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isFocused ? Color.white.opacity(0.14) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isFocused ? Color.white.opacity(0.6) : Color.clear, lineWidth: 2)
            )
            .scaleEffect(isFocused ? 1.05 : 1.0)
            .animation(.easeInOut(duration: 0.14), value: isFocused)
    }
}
