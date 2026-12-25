import SwiftUI

struct CreatePlaylistSheet: View {
    var title: String = "Новый плейлист"
    var submitTitle: String = "Создать"
    let onCancel: () -> Void
    let onCreated: (PlaylistCreatedResponse) async throws -> Void

    @State private var name: String = ""
    @State private var errorMessage: String?
    @State private var isSubmitting: Bool = false
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    AppTheme.accent.opacity(0.1),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 720
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 28) {
                Text(title)
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                TextField("Название плейлиста", text: $name)
                    .font(.system(size: 26, weight: .regular))
                    .tint(AppTheme.accent)
                    .focused($isFieldFocused)
                    .onSubmit {
                        submit()
                    }
                    .disabled(isSubmitting)

                if let errorMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 20))
                        Text(errorMessage)
                            .font(.system(size: 20, weight: .medium))
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(Color(hex: 0xFFB4AB))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(AppTheme.badgeLive.opacity(0.24))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                HStack(spacing: 20) {
                    Button {
                        submit()
                    } label: {
                        HStack(spacing: 12) {
                            if isSubmitting {
                                ProgressView()
                                    .scaleEffect(0.85)
                            }
                            Text(submitTitle)
                                .font(.system(size: 23, weight: .semibold))
                        }
                        .padding(.horizontal, 38)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(TVPillButtonStyle(isPrimary: true))
                    .disabled(isSubmitting)

                    Button {
                        onCancel()
                    } label: {
                        Text("Отмена")
                            .font(.system(size: 23, weight: .semibold))
                            .padding(.horizontal, 34)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(TVPillButtonStyle())
                    .disabled(isSubmitting)

                    Spacer(minLength: 0)
                }
            }
            .padding(44)
            .frame(maxWidth: 860, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(AppTheme.surface)
            )
            .padding(48)
        }
        .onAppear {
            isFieldFocused = true
        }
        .onExitCommand {
            if !isSubmitting {
                onCancel()
            }
        }
    }

    private func submit() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Введите название"
            return
        }
        guard !isSubmitting else {
            return
        }

        isSubmitting = true
        errorMessage = nil

        Task {
            do {
                let created = try await APIClient.shared.createPlaylist(name: trimmed)
                try await onCreated(created)
                isSubmitting = false
            } catch is CancellationError {
                isSubmitting = false
            } catch {
                errorMessage = error.localizedDescription
                isSubmitting = false
            }
        }
    }
}

struct AddToPlaylistSheet: View {
    let item: Item
    let onAdded: (String) -> Void
    let onCancel: () -> Void

    @State private var playlists: [Item] = []
    @State private var isLoading: Bool = false
    @State private var hasLoaded: Bool = false
    @State private var loadErrorMessage: String?
    @State private var actionErrorMessage: String?
    @State private var addingPlaylistID: String?
    @State private var isCreatingNew: Bool = false

    var body: some View {
        if isCreatingNew {
            CreatePlaylistSheet(
                title: "Новый плейлист",
                submitTitle: "Создать и добавить",
                onCancel: {
                    isCreatingNew = false
                },
                onCreated: { created in
                    try await APIClient.shared.addToPlaylist(
                        playlistId: created.id,
                        itemId: item.id,
                        kind: item.kind.playlistItemKindValue
                    )
                    let displayName = created.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "плейлист"
                        : created.name
                    onAdded(displayName)
                }
            )
        } else {
            pickerBody
        }
    }

    private var pickerBody: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    AppTheme.accent.opacity(0.08),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 720
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .top, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Добавить в плейлист")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(item.title)
                            .font(.system(size: 22, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 16)

                    Button {
                        onCancel()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 22, weight: .semibold))
                    }
                    .buttonStyle(TVIconButtonStyle(size: 52))
                }

                if let actionErrorMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 20))
                        Text(actionErrorMessage)
                            .font(.system(size: 20, weight: .medium))
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(Color(hex: 0xFFB4AB))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(AppTheme.badgeLive.opacity(0.24))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Button {
                    actionErrorMessage = nil
                    isCreatingNew = true
                } label: {
                    HStack(spacing: 18) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(AppTheme.surfaceElevated)
                                .frame(width: 56, height: 56)
                            Image(systemName: "plus.circle")
                                .font(.system(size: 26, weight: .semibold))
                                .foregroundStyle(AppTheme.accent)
                        }

                        Text("Создать новый плейлист…")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20)
                    .frame(height: 80)
                    .background(AppTheme.surfaceCard)
                }
                .buttonStyle(TVCardButtonStyle(cornerRadius: 16, focusScale: 1.02, borderWidth: 3))
                .disabled(addingPlaylistID != nil)

                if isLoading && !hasLoaded {
                    HStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.2)
                        Text("Загрузка плейлистов…")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let loadErrorMessage, playlists.isEmpty {
                    ErrorStateView(message: loadErrorMessage) {
                        Task { await loadPlaylists() }
                    }
                } else if playlists.isEmpty {
                    Text("Плейлистов пока нет — создайте новый выше")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 12) {
                            ForEach(playlists) { playlist in
                                Button {
                                    addItem(to: playlist)
                                } label: {
                                    HStack(spacing: 18) {
                                        CoverImageView(item: playlist, size: 56, cornerRadius: 10)

                                        Text(playlist.title)
                                            .font(.system(size: 24, weight: .medium))
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .lineLimit(1)

                                        Spacer(minLength: 16)

                                        if addingPlaylistID == playlist.id {
                                            ProgressView()
                                                .scaleEffect(0.9)
                                        } else {
                                            Image(systemName: "plus")
                                                .font(.system(size: 22, weight: .semibold))
                                                .foregroundStyle(AppTheme.textSecondary)
                                        }
                                    }
                                    .padding(.horizontal, 20)
                                    .frame(height: 80)
                                    .background(AppTheme.surface)
                                }
                                .buttonStyle(TVCardButtonStyle(cornerRadius: 16, focusScale: 1.02, borderWidth: 3))
                                .disabled(addingPlaylistID != nil)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
            .padding(.horizontal, 64)
            .padding(.vertical, 44)
            .frame(maxWidth: 980, maxHeight: .infinity, alignment: .topLeading)
        }
        .task {
            if !hasLoaded {
                await loadPlaylists()
            }
        }
        .onExitCommand {
            onCancel()
        }
    }

    private func loadPlaylists() async {
        isLoading = true
        loadErrorMessage = nil
        do {
            playlists = try await APIClient.shared.myPlaylists()
            hasLoaded = true
            isLoading = false
        } catch is CancellationError {
            isLoading = false
        } catch {
            loadErrorMessage = error.localizedDescription
            isLoading = false
        }
    }

    private func addItem(to playlist: Item) {
        guard addingPlaylistID == nil else {
            return
        }
        addingPlaylistID = playlist.id
        actionErrorMessage = nil

        Task {
            do {
                try await APIClient.shared.addToPlaylist(
                    playlistId: playlist.id,
                    itemId: item.id,
                    kind: item.kind.playlistItemKindValue
                )
                addingPlaylistID = nil
                onAdded(playlist.title)
            } catch is CancellationError {
                addingPlaylistID = nil
            } catch {
                actionErrorMessage = error.localizedDescription
                addingPlaylistID = nil
            }
        }
    }
}
