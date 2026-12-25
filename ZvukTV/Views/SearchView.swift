import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var player: AudioPlayer
    let onSelectCollection: (Item) -> Void

    @State private var query: String = ""
    @State private var lastQuery: String = ""
    @State private var groups: [SearchGroup] = []
    @State private var isLoading: Bool = false
    @State private var hasSearched: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            searchBar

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
                EmptyStateView(
                    systemImage: "music.note.tv",
                    title: "Что послушаем?",
                    subtitle: "Введите название трека, исполнителя, альбома, аудиокниги или подкаста"
                )
            } else {
                resultsList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var nonEmptyGroups: [SearchGroup] {
        groups.filter { !$0.items.isEmpty }
    }

    private var searchBar: some View {
        HStack(spacing: 20) {
            TextField("Что послушаем?", text: $query)
                .font(.system(size: 26, weight: .regular))
                .tint(AppTheme.accent)
                .onSubmit {
                    performSearch()
                }
                .frame(maxWidth: 760)

            Button {
                performSearch()
            } label: {
                Text("Найти")
                    .font(.system(size: 24, weight: .semibold))
                    .padding(.horizontal, 36)
                    .padding(.vertical, 14)
            }
            .buttonStyle(TVPillButtonStyle(isPrimary: true))

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 60)
        .padding(.top, 8)
    }

    private var resultsList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 36) {
                ForEach(nonEmptyGroups) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 24) {
                            Text(group.name)
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)

                            if !group.playableItems.isEmpty {
                                Button {
                                    let playable = group.playableItems
                                    if let first = playable.first {
                                        player.play(items: playable, startingAt: first)
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "play.fill")
                                            .font(.system(size: 18, weight: .bold))
                                        Text("Играть всё")
                                            .font(.system(size: 20, weight: .semibold))
                                    }
                                    .padding(.horizontal, 22)
                                    .padding(.vertical, 10)
                                }
                                .buttonStyle(TVPillButtonStyle(cornerRadius: 18))
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 60)

                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 36) {
                                ForEach(group.items) { item in
                                    MediaCardView(item: item) {
                                        if item.playable {
                                            player.play(items: group.playableItems, startingAt: item)
                                        } else {
                                            onSelectCollection(item)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 60)
                            .padding(.vertical, 24)
                        }
                    }
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 48)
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
}
