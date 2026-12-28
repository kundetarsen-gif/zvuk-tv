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

enum PlaylistAddTarget: Identifiable, Hashable {
    case item(Item)
    case book(Item)

    var id: String {
        switch self {
        case .item(let item):
            return "item:\(item.kind.rawValue):\(item.id)"
        case .book(let book):
            return "book:\(book.id)"
        }
    }

    var title: String {
        switch self {
        case .item(let item), .book(let item):
            return item.title
        }
    }

    var sheetTitle: String {
        switch self {
        case .item:
            return "Добавить в плейлист"
        case .book:
            return "Добавить книгу в плейлист"
        }
    }
}

struct PlaylistAddResult {
    let playlistName: String
    let addedChaptersCount: Int?

    var toastText: String {
        if let count = addedChaptersCount {
            let chapters = russianPlural(count: count, one: "глава", few: "главы", many: "глав")
            return "Книга добавлена в «\(playlistName)» (\(chapters))"
        }
        return "Добавлено в «\(playlistName)»"
    }
}

struct AddToPlaylistSheet: View {
    let target: PlaylistAddTarget
    let onAdded: (PlaylistAddResult) -> Void
    let onCancel: () -> Void

    @State private var playlists: [Item] = []
    @State private var isLoading: Bool = false
    @State private var hasLoaded: Bool = false
    @State private var loadErrorMessage: String?
    @State private var actionErrorMessage: String?
    @State private var addingPlaylistID: String?
    @State private var isCreatingNew: Bool = false

    init(
        target: PlaylistAddTarget,
        onAdded: @escaping (PlaylistAddResult) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.target = target
        self.onAdded = onAdded
        self.onCancel = onCancel
    }

    init(
        item: Item,
        onAdded: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.target = .item(item)
        self.onAdded = { result in
            onAdded(result.playlistName)
        }
        self.onCancel = onCancel
    }

    var body: some View {
        if isCreatingNew {
            CreatePlaylistSheet(
                title: "Новый плейлист",
                submitTitle: "Создать и добавить",
                onCancel: {
                    isCreatingNew = false
                },
                onCreated: { created in
                    let displayName = created.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "плейлист"
                        : created.name
                    switch target {
                    case .item(let item):
                        try await APIClient.shared.addToPlaylist(
                            playlistId: created.id,
                            itemId: item.id,
                            kind: item.kind.playlistItemKindValue
                        )
                        onAdded(PlaylistAddResult(playlistName: displayName, addedChaptersCount: nil))
                    case .book(let book):
                        let added = try await APIClient.shared.addBookToPlaylist(
                            playlistId: created.id,
                            bookId: book.id
                        )
                        onAdded(PlaylistAddResult(playlistName: displayName, addedChaptersCount: added))
                    }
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
                        Text(target.sheetTitle)
                            .font(.system(size: 40, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(target.title)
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
                                    addTarget(to: playlist)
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

    private func addTarget(to playlist: Item) {
        guard addingPlaylistID == nil else {
            return
        }
        addingPlaylistID = playlist.id
        actionErrorMessage = nil

        Task {
            do {
                switch target {
                case .item(let item):
                    try await APIClient.shared.addToPlaylist(
                        playlistId: playlist.id,
                        itemId: item.id,
                        kind: item.kind.playlistItemKindValue
                    )
                    addingPlaylistID = nil
                    onAdded(PlaylistAddResult(playlistName: playlist.title, addedChaptersCount: nil))
                case .book(let book):
                    let added = try await APIClient.shared.addBookToPlaylist(
                        playlistId: playlist.id,
                        bookId: book.id
                    )
                    addingPlaylistID = nil
                    onAdded(PlaylistAddResult(playlistName: playlist.title, addedChaptersCount: added))
                }
            } catch is CancellationError {
                addingPlaylistID = nil
            } catch {
                actionErrorMessage = error.localizedDescription
                addingPlaylistID = nil
            }
        }
    }
}
