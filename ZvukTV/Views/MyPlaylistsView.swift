import SwiftUI

struct MyPlaylistsView: View {
    var bottomPadding: CGFloat = 60
    let onSelectCollection: (Item) -> Void

    @State private var playlists: [Item] = []
    @State private var isLoading: Bool = false
    @State private var hasLoaded: Bool = false
    @State private var errorMessage: String?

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
            } else if hasLoaded && playlists.isEmpty {
                VStack(alignment: .leading, spacing: 28) {
                    headerView
                    EmptyStateView(
                        systemImage: "books.vertical",
                        title: "Плейлистов пока нет"
                    )
                }
                .padding(.horizontal, 48)
                .padding(.top, 12)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        headerView

                        Text("Плейлисты")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)

                        LazyVGrid(columns: columns, spacing: 40) {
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
