import SwiftUI

struct MyPlaylistsView: View {
    var bottomPadding: CGFloat = 48
    var refreshTrigger: UUID = UUID()
    let onSelectCollection: (Item) -> Void
    var onPlaylistsChanged: () -> Void = {}

    @State private var playlists: [Item] = []
    @State private var isLoading: Bool = false
    @State private var hasLoaded: Bool = false
    @State private var errorMessage: String?
    @State private var showCreateSheet: Bool = false

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 32, alignment: .top),
        count: 4
    )

    var body: some View {
        Group {
            if isLoading && !hasLoaded {
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.4)
                    Text("Загрузка коллекции…")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, playlists.isEmpty {
                ErrorStateView(message: errorMessage) {
                    Task { await loadPlaylists(showLoader: true) }
                }
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        headerView

                        Text("Плейлисты")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)

                        LazyVGrid(columns: columns, spacing: 40) {
                            createPlaylistTile

                            ForEach(playlists) { item in
                                MediaCardView(
                                    item: item,
                                    cardSize: 280,
                                    fallbackSubtitle: "Плейлист"
                                ) {
                                    onSelectCollection(item)
                                }
                            }
                        }
                        .padding(.vertical, 12)

                        if hasLoaded && playlists.isEmpty {
                            Text("Плейлистов пока нет")
                                .font(.system(size: 24, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.top, 8)
                        }
                    }
                    .padding(.horizontal, 48)
                    .padding(.top, 12)
                    .padding(.bottom, bottomPadding)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task {
            await loadPlaylists(showLoader: !hasLoaded)
        }
        .onAppear {
            if hasLoaded {
                Task { await loadPlaylists(showLoader: false) }
            }
        }
        .onChange(of: refreshTrigger) { _, _ in
            Task { await loadPlaylists(showLoader: false) }
        }
        .fullScreenCover(isPresented: $showCreateSheet) {
            CreatePlaylistSheet(
                onCancel: {
                    showCreateSheet = false
                },
                onCreated: { created in
                    await loadPlaylists(showLoader: false)
                    onPlaylistsChanged()
                    showCreateSheet = false
                    let newItem = Item(
                        kind: .playlist,
                        id: created.id,
                        title: created.name,
                        subtitle: "",
                        image: "",
                        playable: false
                    )
                    onSelectCollection(newItem)
                }
            )
        }
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Коллекция")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            HStack {
                Text("Вся коллекция")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 11)
                    .background(Color.white)
                    .clipShape(Capsule())
                Spacer(minLength: 0)
            }
        }
    }

    private var createPlaylistTile: some View {
        Button {
            showCreateSheet = true
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(AppTheme.surfaceCard)
                    Image(systemName: "text.badge.plus")
                        .font(.system(size: 62, weight: .medium))
                        .foregroundStyle(Color.white)
                }
                .frame(width: 280, height: 280)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Создать плейлист")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text(" ")
                        .font(.system(size: 18, weight: .regular))
                }
                .frame(width: 280, alignment: .leading)
            }
            .padding(6)
        }
        .buttonStyle(TVCardButtonStyle(cornerRadius: 22, focusScale: 1.05, borderWidth: 4))
    }

    private func loadPlaylists(showLoader: Bool) async {
        if showLoader {
            isLoading = true
        }
        errorMessage = nil
        do {
            let items = try await APIClient.shared.myPlaylists()
            playlists = items
            hasLoaded = true
            isLoading = false
        } catch is CancellationError {
            isLoading = false
        } catch {
            if playlists.isEmpty {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}
