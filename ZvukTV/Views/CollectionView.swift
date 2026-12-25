import SwiftUI

struct CollectionView: View {
    @EnvironmentObject private var player: AudioPlayer
    @Environment(\.dismiss) private var dismiss

    let collection: Item
    var editable: Bool = false
    var bottomPadding: CGFloat = 48
    var onPlaylistsChanged: () -> Void = {}

    @State private var items: [Item] = []
    @State private var isLoading: Bool = false
    @State private var hasLoaded: Bool = false
    @State private var errorMessage: String?
    @State private var mutationErrorMessage: String?
    @State private var removingRowKey: String?
    @State private var showDeleteConfirmation: Bool = false
    @State private var isDeletingPlaylist: Bool = false

    private enum EditableRowFocus: Hashable {
        case play(String)
        case remove(String)
    }

    @FocusState private var focusedRowControl: EditableRowFocus?

    private var isEditablePlaylist: Bool {
        editable && collection.kind == .playlist
    }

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
            VStack(alignment: .leading, spacing: 32) {
                headerView

                if let mutationErrorMessage {
                    HStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 20))
                        Text(mutationErrorMessage)
                            .font(.system(size: 20, weight: .medium))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Color(hex: 0xFFB4AB))
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)
                    .background(AppTheme.badgeLive.opacity(0.24))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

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
                            let rowKey = "\(offset)-\(item.id)"

                            if isEditablePlaylist {
                                let isRowFocused = (focusedRowControl == .play(rowKey) || focusedRowControl == .remove(rowKey))
                                HStack(spacing: 16) {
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
                                    .focused($focusedRowControl, equals: .play(rowKey))

                                    Button {
                                        removeTrack(item: item, at: offset, rowKey: rowKey)
                                    } label: {
                                        HStack(spacing: 8) {
                                            if removingRowKey == rowKey {
                                                ProgressView()
                                                    .scaleEffect(0.8)
                                            } else {
                                                Image(systemName: "minus.circle")
                                                    .font(.system(size: 20, weight: .semibold))
                                            }
                                            Text("Убрать")
                                                .font(.system(size: 19, weight: .semibold))
                                        }
                                        .padding(.horizontal, 20)
                                        .frame(height: 60)
                                    }
                                    .buttonStyle(DestructiveActionButtonStyle())
                                    .opacity(isRowFocused || removingRowKey == rowKey ? 1.0 : 0.42)
                                    .focused($focusedRowControl, equals: .remove(rowKey))
                                    .disabled(removingRowKey != nil || isDeletingPlaylist)
                                }
                            } else {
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
        .alert("Удалить плейлист «\(collection.title)»?", isPresented: $showDeleteConfirmation) {
            Button("Удалить", role: .destructive) {
                Task { await deletePlaylist() }
            }
            Button("Отмена", role: .cancel) {}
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

                HStack(spacing: 20) {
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
                    }

                    if isEditablePlaylist {
                        Button {
                            showDeleteConfirmation = true
                        } label: {
                            HStack(spacing: 10) {
                                if isDeletingPlaylist {
                                    ProgressView()
                                        .scaleEffect(0.85)
                                } else {
                                    Image(systemName: "trash")
                                        .font(.system(size: 20, weight: .semibold))
                                }
                                Text("Удалить плейлист")
                                    .font(.system(size: 22, weight: .semibold))
                            }
                            .padding(.horizontal, 28)
                            .padding(.vertical, 16)
                        }
                        .buttonStyle(DestructiveActionButtonStyle())
                        .disabled(isDeletingPlaylist || removingRowKey != nil)
                    }
                }
                .padding(.top, 10)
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

    private func removeTrack(item: Item, at index: Int, rowKey: String) {
        guard isEditablePlaylist, removingRowKey == nil else {
            return
        }
        removingRowKey = rowKey
        mutationErrorMessage = nil

        Task {
            do {
                try await APIClient.shared.removeFromPlaylist(
                    playlistId: collection.id,
                    itemId: item.id,
                    kind: item.kind.playlistItemKindValue
                )
                if items.indices.contains(index) && items[index].id == item.id {
                    items.remove(at: index)
                } else if let foundIndex = items.firstIndex(where: { $0.id == item.id && $0.kind == item.kind }) {
                    items.remove(at: foundIndex)
                }
                removingRowKey = nil
                onPlaylistsChanged()
            } catch is CancellationError {
                removingRowKey = nil
            } catch {
                mutationErrorMessage = error.localizedDescription
                removingRowKey = nil
            }
        }
    }

    private func deletePlaylist() async {
        guard isEditablePlaylist, !isDeletingPlaylist else {
            return
        }
        isDeletingPlaylist = true
        mutationErrorMessage = nil

        do {
            try await APIClient.shared.deletePlaylist(id: collection.id)
            isDeletingPlaylist = false
            onPlaylistsChanged()
            dismiss()
        } catch is CancellationError {
            isDeletingPlaylist = false
        } catch {
            mutationErrorMessage = error.localizedDescription
            isDeletingPlaylist = false
        }
    }
}

private struct DestructiveActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        DestructiveActionButtonStyleBody(configuration: configuration)
    }
}

private struct DestructiveActionButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .foregroundStyle(isEnabled ? (isFocused ? Color.white : Color(hex: 0xFF6961)) : Color.white.opacity(0.3))
            .background(
                Capsule()
                    .fill(isFocused ? AppTheme.badgeLive : AppTheme.badgeLive.opacity(0.16))
            )
            .overlay(
                Capsule()
                    .stroke(isFocused ? Color.white : AppTheme.badgeLive.opacity(0.38), lineWidth: isFocused ? 2.5 : 1)
            )
            .scaleEffect(configuration.isPressed ? 1.0 : (isFocused ? 1.05 : 1.0))
            .animation(.easeInOut(duration: 0.14), value: isFocused)
    }
}
