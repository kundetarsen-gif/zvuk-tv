import SwiftUI

struct BooksView: View {
    var bottomPadding: CGFloat = 48
    var onPlaylistsChanged: () -> Void = {}
    let onSelectCollection: (Item) -> Void

    @State private var books: [Item] = []
    @State private var isLoading: Bool = false
    @State private var hasLoaded: Bool = false
    @State private var errorMessage: String?
    @State private var bookForPlaylistSheet: Item?
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?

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
                    Text("Загрузка книг…")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, books.isEmpty {
                ErrorStateView(message: errorMessage) {
                    Task { await loadBooks(showLoader: true) }
                }
            } else if hasLoaded && books.isEmpty {
                VStack(alignment: .leading, spacing: 28) {
                    Text("Книги")
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    EmptyStateView(
                        systemImage: "book",
                        title: "Книг нет"
                    )
                }
                .padding(.horizontal, 48)
                .padding(.top, 12)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        if let toastMessage {
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20))
                                Text(toastMessage)
                                    .font(.system(size: 20, weight: .semibold))
                                Spacer(minLength: 0)
                            }
                            .foregroundStyle(AppTheme.accent)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 14)
                            .background(AppTheme.accent.opacity(0.16))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        Text("Книги")
                            .font(.system(size: 44, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)

                        LazyVGrid(columns: columns, spacing: 40) {
                            ForEach(books) { book in
                                MediaCardView(
                                    item: book,
                                    cardSize: 280,
                                    fallbackSubtitle: "Аудиокнига"
                                ) {
                                    onSelectCollection(book)
                                }
                                .playlistItemContextMenu(
                                    item: book,
                                    onAddToPlaylist: {},
                                    onAddBookToPlaylist: {
                                        bookForPlaylistSheet = book
                                    }
                                )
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
            await loadBooks(showLoader: !hasLoaded)
        }
        .onDisappear {
            toastTask?.cancel()
        }
        .fullScreenCover(item: $bookForPlaylistSheet) { book in
            AddToPlaylistSheet(
                target: .book(book),
                onAdded: { result in
                    bookForPlaylistSheet = nil
                    onPlaylistsChanged()
                    showToast(result.toastText)
                },
                onCancel: {
                    bookForPlaylistSheet = nil
                }
            )
        }
    }

    private func loadBooks(showLoader: Bool) async {
        if showLoader {
            isLoading = true
        }
        errorMessage = nil
        do {
            let sections = try await APIClient.shared.fetchHome()
            let booksSection = sections.first {
                $0.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    .localizedCaseInsensitiveCompare("Книги") == .orderedSame
            }
            books = booksSection?.items ?? []
            hasLoaded = true
            isLoading = false
        } catch is CancellationError {
            isLoading = false
        } catch {
            if books.isEmpty {
                errorMessage = error.localizedDescription
            }
            isLoading = false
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
