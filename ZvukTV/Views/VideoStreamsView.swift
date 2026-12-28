import AVFoundation
import Combine
import SwiftUI
import UIKit

struct VideoStreamsView: View {
    @EnvironmentObject private var player: AudioPlayer
    var bottomPadding: CGFloat = 48
    var onPlaylistsChanged: () -> Void = {}
    var onSelectCollection: (Item) -> Void = { _ in }

    @State private var blockTitle: String = "Атмосферные видеопотоки"
    @State private var cards: [VideoStreamCard] = []
    @State private var isLoadingVideos: Bool = false
    @State private var hasLoadedVideos: Bool = false
    @State private var videosErrorMessage: String?
    @State private var selectedVideoIndex: VideoSelection?

    @State private var homeSections: [HomeSection] = []
    @State private var isLoadingHome: Bool = false
    @State private var hasLoadedHome: Bool = false
    @State private var homeErrorMessage: String?
    @State private var playlistSheetTarget: PlaylistAddTarget?
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?

    private struct VideoSelection: Identifiable {
        let index: Int
        var id: Int { index }
    }

    private var nonEmptyHomeSections: [HomeSection] {
        homeSections.filter { !$0.items.isEmpty }
    }

    var body: some View {
        GeometryReader { geometry in
            contentScrollView(totalWidth: geometry.size.width)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            await loadAllIfNeeded()
        }
        .fullScreenCover(item: $selectedVideoIndex) { selection in
            VideoStreamPlayerView(cards: cards, initialIndex: selection.index)
        }
        .fullScreenCover(item: $playlistSheetTarget) { target in
            AddToPlaylistSheet(
                target: target,
                onAdded: { result in
                    playlistSheetTarget = nil
                    onPlaylistsChanged()
                    showToast(result.toastText)
                },
                onCancel: {
                    playlistSheetTarget = nil
                }
            )
        }
        .onDisappear {
            toastTask?.cancel()
        }
    }

    private func contentScrollView(totalWidth: CGFloat) -> some View {
        let outerHorizontalPadding: CGFloat = 48
        let containerPadding: CGFloat = 32
        let spacing: CGFloat = 24
        let gridWidth = max(600, totalWidth - outerHorizontalPadding * 2 - containerPadding * 2)

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 36) {
                if let toastMessage {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 20))
                        Text(toastMessage)
                            .font(.system(size: 20, weight: .semibold))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)
                    .background(AppTheme.accent.opacity(0.16))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                videosSection(
                    containerPadding: containerPadding,
                    gridWidth: gridWidth,
                    spacing: spacing
                )

                homeShelvesSection(containerPadding: containerPadding)
            }
            .padding(.horizontal, outerHorizontalPadding)
            .padding(.top, 12)
            .padding(.bottom, bottomPadding)
        }
    }

    @ViewBuilder
    private func videosSection(
        containerPadding: CGFloat,
        gridWidth: CGFloat,
        spacing: CGFloat
    ) -> some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .center) {
                Text(blockTitle)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer(minLength: 0)
            }

            if isLoadingVideos && !hasLoadedVideos {
                HStack(spacing: 16) {
                    ProgressView()
                        .scaleEffect(1.2)
                    Text("Загрузка видеопотоков…")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 220)
            } else if let videosErrorMessage, cards.isEmpty {
                VStack(spacing: 20) {
                    Text(videosErrorMessage)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .multilineTextAlignment(.center)
                    Button {
                        Task { await loadVideos() }
                    } label: {
                        Text("Повторить")
                            .font(.system(size: 21, weight: .semibold))
                            .padding(.horizontal, 32)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(TVPillButtonStyle(isPrimary: true))
                }
                .frame(maxWidth: .infinity, minHeight: 220)
            } else if hasLoadedVideos && cards.isEmpty {
                HStack(spacing: 14) {
                    Image(systemName: "play.rectangle")
                        .font(.system(size: 28))
                        .foregroundStyle(AppTheme.textSecondary)
                    Text("Видеопотоки недоступны")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                VStack(spacing: spacing) {
                    ForEach(bentoChunks, id: \.startIndex) { chunk in
                        if chunk.cards.count == 5 {
                            fiveCardBentoRow(
                                chunk: chunk,
                                gridWidth: gridWidth,
                                spacing: spacing
                            )
                        } else {
                            remainingCardsGrid(
                                chunk: chunk,
                                gridWidth: gridWidth,
                                spacing: spacing
                            )
                        }
                    }
                }
            }
        }
        .padding(containerPadding)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(AppTheme.surface)
        )
    }

    @ViewBuilder
    private func homeShelvesSection(containerPadding: CGFloat) -> some View {
        if isLoadingHome && !hasLoadedHome {
            HStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.2)
                Text("Загрузка подборок…")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 160)
            .padding(containerPadding)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(AppTheme.surface)
            )
        } else if homeErrorMessage != nil && nonEmptyHomeSections.isEmpty {
            VStack(spacing: 20) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 36))
                    .foregroundStyle(AppTheme.textSecondary)
                Text("Не удалось загрузить подборки")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                if let homeErrorMessage, !homeErrorMessage.isEmpty {
                    Text(homeErrorMessage)
                        .font(.system(size: 19, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                Button {
                    Task { await loadHome() }
                } label: {
                    Text("Повторить")
                        .font(.system(size: 21, weight: .semibold))
                        .padding(.horizontal, 32)
                        .padding(.vertical, 12)
                }
                .buttonStyle(TVPillButtonStyle(isPrimary: true))
            }
            .frame(maxWidth: .infinity)
            .padding(containerPadding)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(AppTheme.surface)
            )
        } else {
            ForEach(nonEmptyHomeSections) { section in
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 20) {
                        Text(section.title)
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)

                        Spacer(minLength: 0)

                        if section.playableItems.count > 1 {
                            Button {
                                let playable = section.playableItems
                                if let first = playable.first {
                                    player.play(items: playable, startingAt: first)
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 16, weight: .bold))
                                    Text("Играть всё")
                                        .font(.system(size: 20, weight: .semibold))
                                }
                                .padding(.horizontal, 26)
                                .padding(.vertical, 11)
                            }
                            .buttonStyle(TVPillButtonStyle())
                        }
                    }
                    .padding(.horizontal, containerPadding)

                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 32) {
                            ForEach(section.items) { item in
                                MediaCardView(item: item, cardSize: 300) {
                                    if item.playable {
                                        player.play(items: section.playableItems, startingAt: item)
                                    } else {
                                        onSelectCollection(item)
                                    }
                                }
                                .playlistItemContextMenu(
                                    item: item,
                                    onAddToPlaylist: {
                                        playlistSheetTarget = .item(item)
                                    },
                                    onAddBookToPlaylist: {
                                        playlistSheetTarget = .book(item)
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, containerPadding)
                        .padding(.vertical, 18)
                    }
                }
                .padding(.vertical, containerPadding)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(AppTheme.surface)
                )
            }
        }
    }

    private struct BentoChunk {
        let startIndex: Int
        let cards: [VideoStreamCard]
    }

    private var bentoChunks: [BentoChunk] {
        var result: [BentoChunk] = []
        var offset = 0
        while offset < cards.count {
            let end = min(offset + 5, cards.count)
            result.append(BentoChunk(startIndex: offset, cards: Array(cards[offset..<end])))
            offset = end
        }
        return result
    }

    private func fiveCardBentoRow(
        chunk: BentoChunk,
        gridWidth: CGFloat,
        spacing: CGFloat
    ) -> some View {
        let largeWidth = floor((gridWidth - spacing) * 0.46)
        let rightWidth = max(200, gridWidth - spacing - largeWidth)
        let smallWidth = floor((rightWidth - spacing) / 2)
        let largeHeight: CGFloat = 600
        let smallHeight: CGFloat = (largeHeight - spacing) / 2

        return HStack(alignment: .top, spacing: spacing) {
            VideoStreamCardView(
                card: chunk.cards[0],
                width: largeWidth,
                height: largeHeight,
                isLarge: true
            ) {
                selectedVideoIndex = VideoSelection(index: chunk.startIndex)
            }

            VStack(spacing: spacing) {
                HStack(spacing: spacing) {
                    VideoStreamCardView(
                        card: chunk.cards[1],
                        width: smallWidth,
                        height: smallHeight,
                        isLarge: false
                    ) {
                        selectedVideoIndex = VideoSelection(index: chunk.startIndex + 1)
                    }

                    VideoStreamCardView(
                        card: chunk.cards[2],
                        width: smallWidth,
                        height: smallHeight,
                        isLarge: false
                    ) {
                        selectedVideoIndex = VideoSelection(index: chunk.startIndex + 2)
                    }
                }

                HStack(spacing: spacing) {
                    VideoStreamCardView(
                        card: chunk.cards[3],
                        width: smallWidth,
                        height: smallHeight,
                        isLarge: false
                    ) {
                        selectedVideoIndex = VideoSelection(index: chunk.startIndex + 3)
                    }

                    VideoStreamCardView(
                        card: chunk.cards[4],
                        width: smallWidth,
                        height: smallHeight,
                        isLarge: false
                    ) {
                        selectedVideoIndex = VideoSelection(index: chunk.startIndex + 4)
                    }
                }
            }
            .frame(width: rightWidth)
        }
    }

    private func remainingCardsGrid(
        chunk: BentoChunk,
        gridWidth: CGFloat,
        spacing: CGFloat
    ) -> some View {
        let count = chunk.cards.count
        let columnsCount = count >= 3 ? 3 : max(1, count)
        let cardWidth = floor((gridWidth - spacing * CGFloat(columnsCount - 1)) / CGFloat(columnsCount))
        let cardHeight: CGFloat = 300

        let rows = stride(from: 0, to: count, by: columnsCount).map { start -> [(Int, VideoStreamCard)] in
            let end = min(start + columnsCount, count)
            return (start..<end).map { idx in (chunk.startIndex + idx, chunk.cards[idx]) }
        }

        return VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: spacing) {
                    ForEach(row, id: \.0) { globalIndex, card in
                        VideoStreamCardView(
                            card: card,
                            width: cardWidth,
                            height: cardHeight,
                            isLarge: false
                        ) {
                            selectedVideoIndex = VideoSelection(index: globalIndex)
                        }
                    }
                    if row.count < columnsCount {
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    private func loadAllIfNeeded() async {
        async let videosTask: Void = {
            if !hasLoadedVideos {
                await loadVideos()
            }
        }()
        async let homeTask: Void = {
            if !hasLoadedHome {
                await loadHome()
            }
        }()
        _ = await (videosTask, homeTask)
    }

    private func loadVideos() async {
        isLoadingVideos = true
        videosErrorMessage = nil
        do {
            let response = try await APIClient.shared.fetchVideos()
            let trimmedTitle = response.title.trimmingCharacters(in: .whitespacesAndNewlines)
            blockTitle = trimmedTitle.isEmpty ? "Атмосферные видеопотоки" : trimmedTitle
            cards = response.cards
            hasLoadedVideos = true
            isLoadingVideos = false
        } catch is CancellationError {
            isLoadingVideos = false
        } catch {
            videosErrorMessage = error.localizedDescription
            isLoadingVideos = false
        }
    }

    private func loadHome() async {
        isLoadingHome = true
        homeErrorMessage = nil
        do {
            let sections = try await APIClient.shared.fetchHome()
            homeSections = sections
            hasLoadedHome = true
            isLoadingHome = false
        } catch is CancellationError {
            isLoadingHome = false
        } catch {
            homeErrorMessage = error.localizedDescription
            isLoadingHome = false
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

struct VideoStreamBadge: View {
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "play.rectangle")
                .font(.system(size: 14, weight: .semibold))
            Text("ВИДЕОПОТОК")
                .font(.system(size: 14, weight: .bold))
                .tracking(0.8)
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.58))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct VideoStreamCardView: View {
    let card: VideoStreamCard
    let width: CGFloat
    let height: CGFloat
    let isLarge: Bool
    let action: () -> Void

    @State private var loadedImage: UIImage?

    private var baseColor: Color {
        Color(hexString: card.bgColor) ?? {
            let hash = stableFNV1aHash(card.id)
            return AppTheme.coverGradients[Int(hash % UInt64(AppTheme.coverGradients.count))].0
        }()
    }

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                if let image = loadedImage ?? (card.imageURL.flatMap { ImageCache.shared.cachedImage(for: $0) }) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .clipped()
                } else {
                    fallbackBackground
                }

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.18),
                        Color.black.opacity(0.1),
                        Color.black.opacity(0.72),
                        Color.black.opacity(0.92)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 0) {
                    VideoStreamBadge()
                    Spacer(minLength: 0)

                    VStack(alignment: .leading, spacing: 8) {
                        Text(card.title)
                            .font(.system(size: isLarge ? 32 : 24, weight: .bold))
                            .foregroundStyle(Color.white)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        if !card.description.isEmpty {
                            Text(card.description)
                                .font(.system(size: isLarge ? 20 : 17, weight: .regular))
                                .foregroundStyle(Color.white.opacity(0.78))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    }
                }
                .padding(isLarge ? 30 : 22)
                .frame(width: width, height: height, alignment: .leading)
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(VideoCardButtonStyle())
        .task(id: card.imageURL) {
            guard let url = card.imageURL else {
                loadedImage = nil
                return
            }
            if let cached = ImageCache.shared.cachedImage(for: url) {
                loadedImage = cached
                return
            }
            loadedImage = await ImageCache.shared.image(for: url)
        }
    }

    private var fallbackBackground: some View {
        ZStack(alignment: .center) {
            LinearGradient(
                colors: [baseColor, baseColor.opacity(0.55), Color(hex: 0x0E0E10)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color.white.opacity(0.2), Color.clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: max(width, height) * 0.75
            )
            Text(card.title)
                .font(.system(size: isLarge ? 48 : 30, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.18))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(24)
        }
        .frame(width: width, height: height)
    }
}

private struct VideoCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        VideoCardButtonStyleBody(configuration: configuration)
    }
}

private struct VideoCardButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isFocused ? Color.white : Color.clear, lineWidth: 4)
            )
            .overlay {
                if isFocused {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 88, height: 88)
                        .shadow(color: Color.black.opacity(0.45), radius: 16, x: 0, y: 8)
                        .overlay(
                            Image(systemName: "play.fill")
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(Color.black)
                                .offset(x: 3)
                        )
                }
            }
            .scaleEffect(configuration.isPressed ? 1.0 : (isFocused ? 1.03 : 1.0))
            .shadow(
                color: isFocused ? Color.black.opacity(0.6) : Color.clear,
                radius: isFocused ? 24 : 0,
                x: 0,
                y: isFocused ? 12 : 0
            )
            .animation(.easeInOut(duration: 0.16), value: isFocused)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct VideoStreamPlayerView: View {
    let cards: [VideoStreamCard]
    let initialIndex: Int

    @Environment(\.dismiss) private var dismiss
    @StateObject private var controller = VideoStreamPlayerController()
    @State private var currentIndex: Int = 0
    @State private var closeTask: Task<Void, Never>?
    @FocusState private var isSurfaceFocused: Bool

    private var currentCard: VideoStreamCard? {
        guard cards.indices.contains(currentIndex) else {
            return nil
        }
        return cards[currentIndex]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VideoPlayerLayerView(player: controller.videoPlayer)
                .ignoresSafeArea()

            if let errorMessage = controller.errorMessage {
                VStack(spacing: 24) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 56, weight: .regular))
                        .foregroundStyle(Color.white.opacity(0.85))
                    Text(errorMessage)
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .multilineTextAlignment(.center)
                    Button {
                        closePlayer()
                    } label: {
                        Text("Закрыть")
                            .font(.system(size: 22, weight: .semibold))
                            .padding(.horizontal, 32)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(TVPillButtonStyle(isPrimary: true))
                }
                .padding(48)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.86).ignoresSafeArea())
            } else {
                Button {
                    controller.togglePlayPause()
                } label: {
                    Color.clear
                        .contentShape(Rectangle())
                }
                .buttonStyle(InvisibleOverlayButtonStyle())
                .focused($isSurfaceFocused)
                .ignoresSafeArea()

                if controller.isPaused {
                    Circle()
                        .fill(Color.black.opacity(0.55))
                        .frame(width: 112, height: 112)
                        .overlay(
                            Image(systemName: "pause.fill")
                                .font(.system(size: 46, weight: .bold))
                                .foregroundStyle(Color.white)
                        )
                        .allowsHitTesting(false)
                }

                if controller.isLoading {
                    ProgressView()
                        .scaleEffect(1.5)
                        .tint(Color.white)
                        .allowsHitTesting(false)
                }

                if let card = currentCard {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer(minLength: 0)
                        VStack(alignment: .leading, spacing: 14) {
                            VideoStreamBadge()

                            Text(card.title)
                                .font(.system(size: 36, weight: .semibold))
                                .foregroundStyle(Color.white)
                                .lineLimit(2)

                            if !card.description.isEmpty {
                                Text(card.description)
                                    .font(.system(size: 22, weight: .regular))
                                    .foregroundStyle(Color.white.opacity(0.78))
                                    .lineLimit(2)
                            }

                            HStack(spacing: 16) {
                                Text("▶⏸ — пауза · ◀▶ — сменить поток · Menu — выход")
                                    .font(.system(size: 17, weight: .regular))
                                    .foregroundStyle(Color.white.opacity(0.55))
                                Spacer(minLength: 0)
                                if cards.count > 1 {
                                    Text("\(currentIndex + 1) / \(cards.count)")
                                        .font(.system(size: 17, weight: .medium))
                                        .foregroundStyle(Color.white.opacity(0.6))
                                        .monospacedDigit()
                                }
                            }
                            .padding(.top, 6)
                        }
                        .padding(.horizontal, 64)
                        .padding(.top, 120)
                        .padding(.bottom, 52)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            LinearGradient(
                                colors: [Color.clear, Color.black.opacity(0.72), Color.black.opacity(0.92)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                }
            }
        }
        .onAppear {
            currentIndex = cards.indices.contains(initialIndex) ? initialIndex : 0
            isSurfaceFocused = true
            startCurrentCard()
        }
        .onDisappear {
            closeTask?.cancel()
            controller.stop()
        }
        .onPlayPauseCommand {
            controller.togglePlayPause()
        }
        .onMoveCommand { direction in
            switch direction {
            case .left:
                switchStream(by: -1)
            case .right:
                switchStream(by: 1)
            default:
                break
            }
        }
        .onExitCommand {
            closePlayer()
        }
        .onChange(of: controller.errorMessage) { _, newValue in
            guard newValue != nil else {
                return
            }
            closeTask?.cancel()
            closeTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if !Task.isCancelled {
                    closePlayer()
                }
            }
        }
    }

    private func startCurrentCard() {
        guard let card = currentCard else {
            controller.reportError()
            return
        }
        controller.load(card: card)
    }

    private func switchStream(by offset: Int) {
        guard cards.count > 1 else {
            return
        }
        closeTask?.cancel()
        let nextIndex = (currentIndex + offset + cards.count) % cards.count
        currentIndex = nextIndex
        controller.load(card: cards[nextIndex])
    }

    private func closePlayer() {
        closeTask?.cancel()
        controller.stop()
        dismiss()
    }
}

private struct InvisibleOverlayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

@MainActor
private final class VideoStreamPlayerController: ObservableObject {
    let videoPlayer = AVQueuePlayer()
    private let audioPlayer = AVPlayer()
    private var playerLooper: AVPlayerLooper?
    private let cleanupBox = VideoObserverCleanupBox()
    private var videoItemObservation: NSKeyValueObservation?
    private var audioItemObservation: NSKeyValueObservation?
    private var sessionID: Int = 0

    @Published private(set) var isPaused: Bool = false
    @Published private(set) var isLoading: Bool = true
    @Published private(set) var errorMessage: String?

    init() {
        videoPlayer.isMuted = true
        videoPlayer.actionAtItemEnd = .none
        audioPlayer.actionAtItemEnd = .none
    }

    func load(card: VideoStreamCard) {
        stop()

        sessionID += 1
        let activeSession = sessionID
        errorMessage = nil
        isPaused = false
        isLoading = true

        guard let videoURL = card.videoMediaURL, let audioURL = card.audioMediaURL else {
            reportError()
            return
        }

        configureAudioSession()

        let videoTemplateItem = AVPlayerItem(url: videoURL)
        videoItemObservation = videoTemplateItem.observe(\.status, options: [.new, .initial]) { [weak self] item, _ in
            let status = item.status
            Task { @MainActor [weak self] in
                guard let self, self.sessionID == activeSession else {
                    return
                }
                if status == .failed {
                    self.stop()
                    self.reportError()
                } else if status == .readyToPlay {
                    self.isLoading = false
                }
            }
        }

        playerLooper = AVPlayerLooper(player: videoPlayer, templateItem: videoTemplateItem)

        let audioItem = AVPlayerItem(url: audioURL)
        audioItemObservation = audioItem.observe(\.status, options: [.new, .initial]) { [weak self] item, _ in
            let status = item.status
            Task { @MainActor [weak self] in
                guard let self, self.sessionID == activeSession else {
                    return
                }
                if status == .failed {
                    self.stop()
                    self.reportError()
                }
            }
        }

        let endToken = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: audioItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.sessionID == activeSession, !self.isPaused else {
                    return
                }
                self.audioPlayer.seek(to: .zero)
                self.audioPlayer.play()
            }
        }

        let failToken = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: audioItem,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.sessionID == activeSession else {
                    return
                }
                self.stop()
                self.reportError()
            }
        }

        cleanupBox.tokens = [endToken, failToken]

        audioPlayer.replaceCurrentItem(with: audioItem)
        videoPlayer.isMuted = true
        videoPlayer.play()
        audioPlayer.play()
    }

    func togglePlayPause() {
        guard errorMessage == nil else {
            return
        }
        if isPaused {
            configureAudioSession()
            isPaused = false
            videoPlayer.play()
            audioPlayer.play()
        } else {
            isPaused = true
            videoPlayer.pause()
            audioPlayer.pause()
        }
    }

    func stop() {
        sessionID += 1
        videoItemObservation?.invalidate()
        videoItemObservation = nil
        audioItemObservation?.invalidate()
        audioItemObservation = nil
        cleanupBox.clear()

        videoPlayer.pause()
        audioPlayer.pause()
        playerLooper?.disableLooping()
        playerLooper = nil
        videoPlayer.removeAllItems()
        audioPlayer.replaceCurrentItem(with: nil)
        isLoading = false
        isPaused = false
    }

    func reportError() {
        errorMessage = "Не удалось запустить видеопоток"
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
        } catch {
            // Audio session activation failure will surface through player item status if fatal.
        }
    }
}

private final class VideoObserverCleanupBox: @unchecked Sendable {
    var tokens: [NSObjectProtocol] = []

    func clear() {
        let center = NotificationCenter.default
        for token in tokens {
            center.removeObserver(token)
        }
        tokens.removeAll()
    }

    deinit {
        clear()
    }
}

private struct VideoPlayerLayerView: UIViewRepresentable {
    let player: AVQueuePlayer

    func makeUIView(context: Context) -> PlayerContainerUIView {
        let view = PlayerContainerUIView()
        view.backgroundColor = .black
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PlayerContainerUIView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
        uiView.playerLayer.videoGravity = .resizeAspectFill
    }
}

private final class PlayerContainerUIView: UIView {
    override static var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    var playerLayer: AVPlayerLayer {
        guard let avLayer = layer as? AVPlayerLayer else {
            return AVPlayerLayer()
        }
        return avLayer
    }
}
