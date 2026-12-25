import SwiftUI

struct RadioView: View {
    @EnvironmentObject private var player: AudioPlayer
    let onOpenNowPlaying: () -> Void

    @State private var stations: [Item] = []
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
                    Text("Загрузка радиостанций…")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage, stations.isEmpty {
                ErrorStateView(message: errorMessage) {
                    Task { await loadStations() }
                }
            } else if hasLoaded && stations.isEmpty {
                EmptyStateView(
                    systemImage: "dot.radiowaves.left.and.right",
                    title: "Радиостанции недоступны"
                )
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        Text("Радио")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)

                        LazyVGrid(columns: columns, spacing: 44) {
                            ForEach(stations) { station in
                                MediaCardView(item: station, showLiveBadge: true) {
                                    player.playRadio(station)
                                    onOpenNowPlaying()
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
            await loadStations()
        }
    }

    private func loadStations() async {
        isLoading = true
        errorMessage = nil
        do {
            let fetched = try await APIClient.shared.radioStations()
            stations = fetched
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
