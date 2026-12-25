import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case radio
    case search
    case playlists
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .radio:
            return "Радио"
        case .search:
            return "Поиск"
        case .playlists:
            return "Плейлисты"
        case .settings:
            return "Настройки"
        }
    }

    var systemImage: String {
        switch self {
        case .radio:
            return "dot.radiowaves.left.and.right"
        case .search:
            return "magnifyingglass"
        case .playlists:
            return "music.note.list"
        case .settings:
            return "gearshape"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var player: AudioPlayer
    @State private var selectedTab: AppTab = .search
    @State private var navigationPath: [Item] = []
    @State private var showNowPlaying = false

    var body: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()

            VStack(spacing: 0) {
                NavigationStack(path: $navigationPath) {
                    VStack(spacing: 0) {
                        topTabBar
                        activeTabContent
                    }
                    .background(AppTheme.background.ignoresSafeArea())
                    .navigationDestination(for: Item.self) { item in
                        CollectionView(collection: item)
                            .background(AppTheme.background.ignoresSafeArea())
                    }
                }

                if let currentItem = player.currentItem {
                    MiniPlayerBar(
                        item: currentItem,
                        onOpenNowPlaying: { showNowPlaying = true }
                    )
                }
            }
        }
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingView()
                .environmentObject(player)
        }
        .onPlayPauseCommand {
            player.togglePlayPause()
        }
    }

    private var topTabBar: some View {
        HStack(spacing: 20) {
            HStack(spacing: 12) {
                Circle()
                    .fill(AppTheme.accent)
                    .frame(width: 14, height: 14)
                Text("Звук")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .padding(.trailing, 28)

            ForEach(AppTab.allCases) { tab in
                Button {
                    selectedTab = tab
                    navigationPath.removeAll()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 20, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 24, weight: selectedTab == tab ? .bold : .medium))
                    }
                    .padding(.horizontal, 26)
                    .padding(.vertical, 12)
                }
                .buttonStyle(TVPillButtonStyle(isSelected: selectedTab == tab, cornerRadius: 22))
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 60)
        .padding(.top, 36)
        .padding(.bottom, 20)
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch selectedTab {
        case .radio:
            RadioView(onOpenNowPlaying: { showNowPlaying = true })
        case .search:
            SearchView(onSelectCollection: { navigationPath.append($0) })
        case .playlists:
            MyPlaylistsView(onSelectCollection: { navigationPath.append($0) })
        case .settings:
            SettingsView()
        }
    }
}

private struct MiniPlayerBar: View {
    @EnvironmentObject private var player: AudioPlayer
    let item: Item
    let onOpenNowPlaying: () -> Void

    var body: some View {
        HStack(spacing: 24) {
            Button(action: onOpenNowPlaying) {
                HStack(spacing: 20) {
                    CoverImageView(item: item, size: 72, cornerRadius: 12)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title)
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        HStack(spacing: 12) {
                            if !player.miniPlayerStatusText.isEmpty {
                                Text(player.miniPlayerStatusText)
                                    .font(.system(size: 19, weight: .medium))
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            if !item.subtitle.isEmpty && !player.isRadio {
                                Text("• \(item.subtitle)")
                                    .font(.system(size: 19, weight: .regular))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .lineLimit(1)
                            }
                            QualityBadge(quality: player.currentQuality)
                        }
                    }

                    Spacer(minLength: 16)

                    Text("Сейчас играет")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(AppTheme.accent)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(AppTheme.surfaceElevated)
            }
            .buttonStyle(TVCardButtonStyle(cornerRadius: 16))

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 28, weight: .bold))
                    .frame(width: 82, height: 82)
            }
            .buttonStyle(TVPillButtonStyle(isPrimary: true, cornerRadius: 16))
        }
        .padding(.horizontal, 60)
        .padding(.vertical, 18)
        .background(
            Color(hex: 0x0A0E0C).opacity(0.96)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 1)
                }
        )
    }
}
