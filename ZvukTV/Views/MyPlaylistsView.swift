import SwiftUI

struct MyPlaylistsView: View {
    let onSelectCollection: (Item) -> Void

    @State private var playlists: [Item] = []
    @State private var isLoading: Bool = false
    @State private var hasLoaded: Bool = false
    @State private var errorMessage: String?

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 36, alignment: .top),
        count: 4
    )

    var body: some View {
        Group {
            if isLoading && !hasLoaded {
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.4)
                    Text("Загрузка плейлистов…")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, playlists.isEmpty {
                ErrorStateView(message: errorMessage) {
                    Task { await loadPlaylists(showLoader: true) }
                }
            } else if hasLoaded && playlists.isEmpty {
                EmptyStateView(
                    systemImage: "music.note.list",
                    title: "Плейлистов пока нет"
                )
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        Text("Мои плейлисты")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)

                        LazyVGrid(columns: columns, spacing: 44) {
                            ForEach(playlists) { item in
                                MediaCardView(item: item) {
                                    onSelectCollection(item)
                                }
                            }
                        }
                        .padding(.vertical, 16)
                    }
                    .padding(.horizontal, 60)
                    .padding(.top, 12)
                    .padding(.bottom, 48)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            await loadPlaylists(showLoader: !hasLoaded)
        }
        .onAppear {
            if hasLoaded {
                Task { await loadPlaylists(showLoader: false) }
            }
        }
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
