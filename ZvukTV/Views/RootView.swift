import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case search
    case collection
    case radio
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home:
            return "Главная"
        case .search:
            return "Поиск"
        case .collection:
            return "Коллекция"
        case .radio:
            return "Радио"
        case .settings:
            return "Настройки"
        }
    }

    var systemImage: String {
        switch self {
        case .home:
            return "house"
        case .search:
            return "magnifyingglass"
        case .collection:
            return "books.vertical"
        case .radio:
            return "radio"
        case .settings:
            return "gearshape"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var player: AudioPlayer
    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedTab: AppTab = .home
    @State private var navigationPath: [Item] = []
    @State private var showNowPlaying = false
    @State private var nowPlayingInitialTab: NowPlayingTab = .track
    @State private var searchFocusTrigger = UUID()

    private var contentBottomPadding: CGFloat {
        player.currentItem != nil ? 280 : 60
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            backgroundView

            VStack(spacing: 0) {
                topBar

                HStack(spacing: 0) {
                    sidebar

                    NavigationStack(path: $navigationPath) {
                        activeTabContent
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background(Color.clear)
                            .navigationDestination(for: Item.self) { item in
                                CollectionView(
                                    collection: item,
                                    bottomPadding: contentBottomPadding
                                )
                                .background(backgroundView)
                            }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            if let currentItem = player.currentItem, !showNowPlaying {
                MiniPlayerOverlay(
                    item: currentItem,
                    onOpenNowPlaying: { tab in
                        nowPlayingInitialTab = tab
                        showNowPlaying = true
                    }
                )
                .padding(.trailing, 48)
                .padding(.bottom, 48)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: player.currentItem?.id)
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingView(initialTab: nowPlayingInitialTab)
                .environmentObject(player)
        }
        .onPlayPauseCommand {
            if player.currentItem != nil {
                player.togglePlayPause()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            player.handleScenePhaseChange(isActive: newPhase == .active)
        }
    }

    private var backgroundView: some View {
        ZStack {
            AppTheme.background
            RadialGradient(
                colors: [
                    AppTheme.accent.opacity(0.11),
                    AppTheme.accent.opacity(0.03),
                    Color.clear
                ],
                center: UnitPoint(x: 0.56, y: 0.04),
                startRadius: 20,
                endRadius: 900
            )
        }
        .ignoresSafeArea()
    }

    private var topBar: some View {
        HStack(spacing: 32) {
            HStack(spacing: 12) {
                Image(systemName: "waveform")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(AppTheme.accent)
                Text("Звук")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .frame(width: 248, alignment: .leading)
            .padding(.leading, 32)

            Button {
                selectedTab = .search
                navigationPath.removeAll()
                searchFocusTrigger = UUID()
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                    Text("Найти трек, подкаст, книгу...")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 28)
                .frame(maxWidth: 760, minHeight: 62)
                .background(AppTheme.surfaceCard)
            }
            .buttonStyle(TVPlainFocusButtonStyle(cornerRadius: 31))

            Spacer(minLength: 0)
        }
        .frame(height: 116)
        .padding(.trailing, 48)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(AppTab.allCases) { tab in
                Button {
                    selectedTab = tab
                    navigationPath.removeAll()
                } label: {
                    HStack(spacing: 18) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 22, weight: selectedTab == tab ? .semibold : .regular))
                            .frame(width: 28, alignment: .center)
                        Text(tab.title)
                            .font(.system(size: 23, weight: selectedTab == tab ? .bold : .medium))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(TVSidebarItemStyle(isSelected: selectedTab == tab))
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .frame(width: 280)
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch selectedTab {
        case .home:
            VideoStreamsView(bottomPadding: contentBottomPadding)
        case .search:
            SearchView(
                focusTrigger: searchFocusTrigger,
                bottomPadding: contentBottomPadding,
                onSelectCollection: { navigationPath.append($0) }
            )
        case .collection:
            MyPlaylistsView(
                bottomPadding: contentBottomPadding,
                onSelectCollection: { navigationPath.append($0) }
            )
        case .radio:
            RadioView(
                bottomPadding: contentBottomPadding,
                onOpenNowPlaying: {
                    nowPlayingInitialTab = .track
                    showNowPlaying = true
                }
            )
        case .settings:
            SettingsView(bottomPadding: contentBottomPadding)
        }
    }
}

private struct MiniPlayerOverlay: View {
    @EnvironmentObject private var player: AudioPlayer
    let item: Item
    let onOpenNowPlaying: (NowPlayingTab) -> Void

    private enum MiniFocus: Hashable {
        case expand
        case close
        case body
        case previous
        case playPause
        case next
        case shuffle
        case repeatMode
        case queue
    }

    @FocusState private var focusedControl: MiniFocus?

    private var isContainerHighlighted: Bool {
        focusedControl != nil
    }

    private var progressFraction: Double {
        guard player.duration > 0, player.currentTime.isFinite else {
            return 0
        }
        return min(1, max(0, player.currentTime / player.duration))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            topRow
            mainRow
            progressRow
            bottomRow
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 18)
        .frame(width: 820)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(AppTheme.miniPlayerBackground.opacity(0.96))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(
                    isContainerHighlighted ? Color.white : Color.white.opacity(0.1),
                    lineWidth: isContainerHighlighted ? 4 : 1
                )
        )
        .scaleEffect(isContainerHighlighted ? 1.03 : 1.0)
        .shadow(color: Color.black.opacity(0.6), radius: 32, x: 0, y: 16)
        .animation(.easeInOut(duration: 0.15), value: isContainerHighlighted)
    }

    private var topRow: some View {
        HStack {
            Button {
                onOpenNowPlaying(.track)
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 18, weight: .semibold))
            }
            .buttonStyle(TVIconButtonStyle(size: 40))
            .focused($focusedControl, equals: .expand)

            Spacer(minLength: 0)

            dragHandleDots

            Spacer(minLength: 0)

            Button {
                player.stop()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .semibold))
            }
            .buttonStyle(TVIconButtonStyle(size: 40))
            .focused($focusedControl, equals: .close)
        }
    }

    private var dragHandleDots: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle()
                        .fill(Color.white.opacity(0.32))
                        .frame(width: 4, height: 4)
                }
            }
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle()
                        .fill(Color.white.opacity(0.32))
                        .frame(width: 4, height: 4)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var mainRow: some View {
        HStack(spacing: 18) {
            Button {
                onOpenNowPlaying(.track)
            } label: {
                HStack(spacing: 16) {
                    CoverImageView(item: item, size: 72, cornerRadius: 10)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        Text(item.subtitle.isEmpty ? player.miniPlayerStatusText : item.subtitle)
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
            }
            .buttonStyle(TVPlainFocusButtonStyle(cornerRadius: 14))
            .focused($focusedControl, equals: .body)

            HStack(spacing: 10) {
                Button {
                    player.previous()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 26, weight: .semibold))
                }
                .buttonStyle(TVIconButtonStyle(size: 56))
                .disabled(!player.canGoPrevious)
                .focused($focusedControl, equals: .previous)

                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 30, weight: .bold))
                        .offset(x: player.isPlaying ? 0 : 1.5)
                }
                .buttonStyle(TVIconButtonStyle(size: 62))
                .focused($focusedControl, equals: .playPause)

                Button {
                    player.next()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 26, weight: .semibold))
                }
                .buttonStyle(TVIconButtonStyle(size: 56))
                .disabled(!player.canGoNext)
                .focused($focusedControl, equals: .next)
            }
        }
    }

    @ViewBuilder
    private var progressRow: some View {
        if player.isRadio {
            HStack(spacing: 8) {
                Circle()
                    .fill(AppTheme.badgeLive)
                    .frame(width: 9, height: 9)
                Text("ПРЯМОЙ ЭФИР")
                    .font(.system(size: 14, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(Color.white.opacity(0.9))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
        } else {
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.2))
                        .frame(height: 4)
                    Capsule()
                        .fill(Color.white)
                        .frame(width: max(0, width * progressFraction), height: 4)
                }
            }
            .frame(height: 4)
            .padding(.horizontal, 6)
        }
    }

    private var bottomRow: some View {
        HStack(spacing: 10) {
            Button {
                player.toggleShuffle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 21, weight: .semibold))
            }
            .buttonStyle(TVIconButtonStyle(size: 48, isActive: player.isShuffled))
            .disabled(!player.canShuffle)
            .focused($focusedControl, equals: .shuffle)

            Button {
                player.cycleRepeatMode()
            } label: {
                Image(systemName: player.repeatMode.systemImage)
                    .font(.system(size: 21, weight: .semibold))
            }
            .buttonStyle(TVIconButtonStyle(size: 48, isActive: player.repeatMode.isActive))
            .disabled(!player.canRepeat)
            .focused($focusedControl, equals: .repeatMode)

            Button {
                onOpenNowPlaying(.queue)
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 21, weight: .semibold))
            }
            .buttonStyle(TVIconButtonStyle(size: 48))
            .disabled(player.isRadio)
            .focused($focusedControl, equals: .queue)

            if focusedControl == .shuffle {
                Text("Рулетка (перемешать очередь)")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppTheme.accent)
                    .lineLimit(1)
                    .padding(.leading, 6)
            }

            Spacer(minLength: 8)

            QualityBitrateView(
                quality: player.currentQuality,
                bitrateKbps: player.bitrateKbps
            )
        }
    }
}
