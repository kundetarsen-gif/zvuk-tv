import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var player: AudioPlayer
    var focusTrigger: UUID = UUID()
    var bottomPadding: CGFloat = 48
    var onPlaylistsChanged: () -> Void = {}
    let onSelectCollection: (Item) -> Void

    @State private var query: String = ""
    @State private var lastQuery: String = ""
    @State private var groups: [SearchGroup] = []
    @State private var isLoading: Bool = false
    @State private var hasSearched: Bool = false
    @State private var errorMessage: String?
    @State private var playlistSheetTarget: PlaylistAddTarget?
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?
    @FocusState private var isSearchFieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            searchBar

            if let toastMessage {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 19))
                    Text(toastMessage)
                        .font(.system(size: 19, weight: .semibold))
                }
                .foregroundStyle(AppTheme.accent)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(AppTheme.accent.opacity(0.16))
                .clipShape(Capsule())
                .padding(.horizontal, 48)
            }

            if isLoading {
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.4)
                    Text("Поиск…")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage {
                ErrorStateView(message: errorMessage) {
                    performSearch(overrideQuery: lastQuery)
                }
            } else if hasSearched && nonEmptyGroups.isEmpty {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "Ничего не нашлось",
                    subtitle: "Попробуйте другой запрос"
                )
            } else if !hasSearched {
                VStack(spacing: 18) {
                    Text("Что послушаем?")
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .multilineTextAlignment(.center)
                    Text("Введите название трека, альбома, плейлиста, книги или подкаста")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 780)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, bottomPadding)
            } else {
                resultsList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: focusTrigger) { _, _ in
            isSearchFieldFocused = true
        }
        .onDisappear {
            toastTask?.cancel()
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
    }

    private var nonEmptyGroups: [SearchGroup] {
        groups.filter { !$0.items.isEmpty }
    }

    private var searchBar: some View {
        HStack(spacing: 20) {
            TextField("Найти трек, подкаст, книгу...", text: $query)
                .font(.system(size: 26, weight: .regular))
                .tint(AppTheme.accent)
                .focused($isSearchFieldFocused)
                .onSubmit {
                    performSearch()
                }
                .frame(maxWidth: 760)

            Button {
                performSearch()
            } label: {
                Text("Найти")
                    .font(.system(size: 23, weight: .semibold))
                    .padding(.horizontal, 36)
                    .padding(.vertical, 14)
            }
            .buttonStyle(TVPillButtonStyle(isPrimary: true))

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 48)
        .padding(.top, 12)
    }

    private var resultsList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 36) {
                ForEach(nonEmptyGroups) { group in
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 24) {
                            Text(group.name)
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)

                            Spacer(minLength: 0)

                            if group.playableItems.count > 1 {
                                Button {
                                    let playable = group.playableItems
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
                        .padding(.horizontal, 48)

                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 32) {
                                ForEach(group.items) { item in
                                    MediaCardView(item: item, cardSize: 300) {
                                        if item.playable {
                                            player.play(items: group.playableItems, startingAt: item)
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
                            .padding(.horizontal, 48)
                            .padding(.vertical, 24)
                        }
                    }
                }
            }
            .padding(.top, 8)
            .padding(.bottom, bottomPadding)
        }
    }

    private func performSearch(overrideQuery: String? = nil) {
        let trimmed = (overrideQuery ?? query).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }

        lastQuery = trimmed
        isLoading = true
        errorMessage = nil

        Task {
            do {
                let fetchedGroups = try await APIClient.shared.search(query: trimmed)
                groups = fetchedGroups
                hasSearched = true
                isLoading = false
            } catch is CancellationError {
                isLoading = false
            } catch {
                errorMessage = error.localizedDescription
                isLoading = false
            }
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
