import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var player: AudioPlayer
    let collection: Item

    @State private var items: [Item] = []
    @State private var isLoading: Bool = false
    @State private var hasLoaded: Bool = false
    @State private var errorMessage: String?

    private var playableItems: [Item] {
        items.filter(\.playable)
    }

    private var countText: String? {
        guard hasLoaded, !items.isEmpty else {
            return nil
        }
        switch collection.kind {
        case .book:
            return russianPlural(count: items.count, one: "глава", few: "главы", many: "глав")
        case .podcast:
            return russianPlural(count: items.count, one: "выпуск", few: "выпуска", many: "выпусков")
        default:
            return russianPlural(count: items.count, one: "трек", few: "трека", many: "треков")
        }
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 36) {
                headerView

                if isLoading {
                    VStack(spacing: 18) {
                        ProgressView()
                            .scaleEffect(1.3)
                        Text("Загрузка…")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                } else if let errorMessage {
                    ErrorStateView(message: errorMessage) {
                        Task { await loadCollection() }
                    }
                } else if hasLoaded && items.isEmpty {
                    EmptyStateView(
                        systemImage: "music.note",
                        title: "Список пуст"
                    )
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(items.enumerated()), id: \.offset) { offset, item in
                            let isCurrent = player.currentItem?.id == item.id && player.currentItem?.kind == item.kind
                            TrackRowView(
                                indexNumber: offset + 1,
                                item: item,
                                isCurrent: isCurrent,
                                isPlaying: isCurrent && player.isPlaying
                            ) {
                                if item.playable {
                                    player.play(items: playableItems, startingAt: item)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding(.horizontal, 60)
            .padding(.top, 44)
            .padding(.bottom, 60)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .task(id: collection.id) {
            await loadCollection()
        }
    }

    private var headerView: some View {
        HStack(alignment: .center, spacing: 40) {
            CoverImageView(item: collection, size: 240, cornerRadius: 20)

            VStack(alignment: .leading, spacing: 14) {
                if !collection.kind.russianKindName.isEmpty {
                    Text(collection.kind.russianKindName.uppercased())
                        .font(.system(size: 18, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(AppTheme.accent)
                }

                Text(collection.title)
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)

                if !collection.subtitle.isEmpty {
                    Text(collection.subtitle)
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                }

                if let countText {
                    Text(countText)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                if !playableItems.isEmpty {
                    Button {
                        if let first = playableItems.first {
                            player.play(items: playableItems, startingAt: first)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 20, weight: .bold))
                            Text("Играть всё")
                                .font(.system(size: 22, weight: .semibold))
                        }
                        .padding(.horizontal, 34)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(TVPillButtonStyle(isPrimary: true))
                    .padding(.top, 8)
                }
            }

            Spacer(minLength: 0)
        }
    }

    private func loadCollection() async {
        isLoading = true
        errorMessage = nil
        do {
            let fetched = try await APIClient.shared.collection(kind: collection.kind, id: collection.id)
            items = fetched
            hasLoaded = true
            isLoading = false
        } catch is CancellationError {
            isLoading = false
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
}
