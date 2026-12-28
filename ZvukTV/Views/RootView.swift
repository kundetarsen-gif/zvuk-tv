import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case search
    case collection
    case radio
    case books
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
        case .books:
            return "Книги"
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
        case .books:
            return "book"
        case .settings:
            return "gearshape"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var player: AudioPlayer
    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedTab: AppTab = .home
    @State private var navigationPath: [CollectionDestination] = []
    @State private var showNowPlaying = false
    @State private var nowPlayingInitialTab: NowPlayingTab = .track
    @State private var searchFocusTrigger = UUID()
    @State private var playlistsRevision = UUID()

    private let contentBottomPadding: CGFloat = 48

    var body: some View {
        ZStack {
            backgroundView

            VStack(spacing: 0) {
                topBar

                HStack(spacing: 0) {
                    sidebar
                        .focusSection()

                    NavigationStack(path: $navigationPath) {
                        activeTabContent
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background(Color.clear)
                            .navigationDestination(for: CollectionDestination.self) { destination in
                                CollectionView(
                                    collection: destination.item,
                                    editable: destination.editable,
                                    bottomPadding: contentBottomPadding,
                                    refreshTrigger: playlistsRevision,
                                    onPlaylistsChanged: {
                                        playlistsRevision = UUID()
                                    }
                                )
                                .background(backgroundView)
                            }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .focusSection()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let currentItem = player.currentItem {
                    MiniPlayerBar(
                        item: currentItem,
                        onOpenNowPlaying: { tab in
                            nowPlayingInitialTab = tab
                            showNowPlaying = true
                        }
                    )
                    .focusSection()
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: player.currentItem?.id)
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingView(
                initialTab: nowPlayingInitialTab,
                onPlaylistsChanged: {
                    playlistsRevision = UUID()
                }
            )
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

            if player.currentItem != nil {
                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(height: 1)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)

                Button {
                    nowPlayingInitialTab = .track
                    showNowPlaying = true
                } label: {
                    HStack(spacing: 18) {
                        Image(systemName: "play.circle")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(AppTheme.accent)
                            .frame(width: 28, alignment: .center)
                        Text("Сейчас играет")
                            .font(.system(size: 22, weight: .semibold))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(TVSidebarItemStyle(isSelected: false))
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
            VideoStreamsView(
                bottomPadding: contentBottomPadding,
                onPlaylistsChanged: {
                    playlistsRevision = UUID()
                },
                onSelectCollection: {
                    navigationPath.append(CollectionDestination(item: $0, editable: false))
                }
            )
        case .search:
            SearchView(
                focusTrigger: searchFocusTrigger,
                bottomPadding: contentBottomPadding,
                onPlaylistsChanged: {
                    playlistsRevision = UUID()
                },
                onSelectCollection: {
                    navigationPath.append(CollectionDestination(item: $0, editable: false))
                }
            )
        case .collection:
            MyPlaylistsView(
                bottomPadding: contentBottomPadding,
                refreshTrigger: playlistsRevision,
                onSelectCollection: {
                    navigationPath.append(CollectionDestination(item: $0, editable: true))
                },
                onPlaylistsChanged: {
                    playlistsRevision = UUID()
                }
            )
        case .radio:
            RadioView(
                bottomPadding: contentBottomPadding,
                onOpenNowPlaying: {
                    nowPlayingInitialTab = .track
                    showNowPlaying = true
                }
            )
        case .books:
            BooksView(
                bottomPadding: contentBottomPadding,
                onPlaylistsChanged: {
                    playlistsRevision = UUID()
                },
                onSelectCollection: {
                    navigationPath.append(CollectionDestination(item: $0, editable: false))
                }
            )
        case .settings:
            SettingsView(bottomPadding: contentBottomPadding)
        }
    }
}

private struct MiniPlayerBar: View {
    @EnvironmentObject private var player: AudioPlayer
    let item: Item
    let onOpenNowPlaying: (NowPlayingTab) -> Void

    private enum MiniFocus: Hashable {
        case body
        case previous
        case playPause
        case next
        case shuffle
        case repeatMode
        case queue
        case expand
        case close
    }

    @FocusState private var focusedControl: MiniFocus?

    private var progressFraction: Double {
        guard player.duration > 0, player.currentTime.isFinite else {
            return 0
        }
        return min(1, max(0, player.currentTime / player.duration))
    }

    var body: some View {
        VStack(spacing: 0) {
            progressTopStrip

            HStack(spacing: 24) {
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

                            if player.isRadio {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(AppTheme.badgeLive)
                                        .frame(width: 8, height: 8)
                                    Text("ПРЯМОЙ ЭФИР")
                                        .font(.system(size: 15, weight: .bold))
                                        .tracking(0.6)
                                        .foregroundStyle(Color.white.opacity(0.9))
                                }
                            } else {
                                Text(item.subtitle.isEmpty ? player.miniPlayerStatusText : item.subtitle)
                                    .font(.system(size: 18, weight: .regular))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .lineLimit(1)
                            }
                        }

                        Spacer(minLength: 8)
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 8)
                }
                .buttonStyle(TVPlainFocusButtonStyle(cornerRadius: 14))
                .frame(maxWidth: 520, alignment: .leading)
                .focused($focusedControl, equals: .body)

                HStack(spacing: 10) {
                    Button {
                        player.previous()
                    } label: {
                        Image(systemName: "backward.end.fill")
                            .font(.system(size: 24, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 52))
                    .disabled(!player.canGoPrevious)
                    .focused($focusedControl, equals: .previous)

                    Button {
                        player.togglePlayPause()
                    } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 28, weight: .bold))
                            .offset(x: player.isPlaying ? 0 : 1.5)
                    }
                    .buttonStyle(TVIconButtonStyle(size: 62, isPrimary: true))
                    .focused($focusedControl, equals: .playPause)

                    Button {
                        player.next()
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 24, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 52))
                    .disabled(!player.canGoNext)
                    .focused($focusedControl, equals: .next)
                }

                Spacer(minLength: 12)

                HStack(spacing: 10) {
                    Button {
                        player.toggleShuffle()
                    } label: {
                        Image(systemName: "shuffle")
                            .font(.system(size: 20, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 48, isActive: player.isShuffled))
                    .disabled(!player.canShuffle)
                    .focused($focusedControl, equals: .shuffle)

                    Button {
                        player.cycleRepeatMode()
                    } label: {
                        Image(systemName: player.repeatMode.systemImage)
                            .font(.system(size: 20, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 48, isActive: player.repeatMode.isActive))
                    .disabled(!player.canRepeat)
                    .focused($focusedControl, equals: .repeatMode)

                    Button {
                        onOpenNowPlaying(.queue)
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 20, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 48))
                    .disabled(player.isRadio)
                    .focused($focusedControl, equals: .queue)
                }

                QualityBitrateView(
                    quality: player.currentQuality,
                    bitrateKbps: player.bitrateKbps
                )
                .padding(.leading, 4)

                HStack(spacing: 8) {
                    Button {
                        onOpenNowPlaying(.track)
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 18, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 46))
                    .focused($focusedControl, equals: .expand)

                    Button {
                        player.stop()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 46))
                    .focused($focusedControl, equals: .close)
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 14)
        }
        .background(AppTheme.surface)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
        }
        .overlay(alignment: .topTrailing) {
            if focusedControl == .shuffle {
                Text("Рулетка (перемешать очередь)")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                    .background(AppTheme.surfaceCard)
                    .clipShape(Capsule())
                    .padding(.trailing, 40)
                    .offset(y: -26)
            }
        }
    }

    @ViewBuilder
    private var progressTopStrip: some View {
        if player.isRadio {
            Color.clear
                .frame(height: 4)
        } else {
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white.opacity(0.14))
                        .frame(height: 4)
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: max(0, width * progressFraction), height: 4)
                }
            }
            .frame(height: 4)
        }
    }
}
