import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var player: AudioPlayer
    let collection: Item
    var bottomPadding: CGFloat = 60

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

    private var subtitleLine: String {
        var parts: [String] = []
        if !collection.kind.russianKindName.isEmpty {
            parts.append(collection.kind.russianKindName)
        }
        if !collection.subtitle.isEmpty && collection.subtitle != collection.title {
            parts.append(collection.subtitle)
        }
        if let countText {
            parts.append(countText)
        }
        return parts.joined(separator: " · ")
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
                    LazyVStack(spacing: 8) {
                        ForEach(Array(items.enumerated()), id: \.offset) { offset, item in
                            let isCurrent = player.currentItem?.id == item.id && player.currentItem?.kind == item.kind
                            TrackRowView(
                                indexNumber: offset + 1,
                                item: item,
                                isCurrent: isCurrent,
                                isPlaying: isCurrent && player.isPlaying,
                                showGreenDotForCurrent: true
                            ) {
                                if item.playable {
                                    player.play(items: playableItems, startingAt: item)
                                }
                            }
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(AppTheme.surface)
                    )
                }
            }
            .padding(.horizontal, 48)
            .padding(.top, 24)
            .padding(.bottom, bottomPadding)
        }
        .task(id: collection.id) {
            await loadCollection()
        }
    }

    private var headerView: some View {
        HStack(alignment: .center, spacing: 40) {
            CoverImageView(item: collection, size: 240, cornerRadius: 16)
                .shadow(color: Color.black.opacity(0.45), radius: 22, x: 0, y: 12)

            VStack(alignment: .leading, spacing: 14) {
                Text(collection.title)
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)

                if !subtitleLine.isEmpty {
                    Text(subtitleLine)
                        .font(.system(size: 24, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                }

                if !playableItems.isEmpty {
                    Button {
                        if let first = playableItems.first {
                            player.play(items: playableItems, startingAt: first)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 22, weight: .bold))
                            Text("Слушать")
                                .font(.system(size: 24, weight: .semibold))
                        }
                        .padding(.horizontal, 42)
                        .padding(.vertical, 16)
                    }
                    .buttonStyle(TVPillButtonStyle(isPrimary: true))
                    .padding(.top, 10)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(28)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(AppTheme.surface)
        )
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
