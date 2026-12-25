import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject private var player: AudioPlayer
    @Environment(\.dismiss) private var dismiss

    private enum ControlFocus: Hashable {
        case scrubber
        case playPause
    }

    @FocusState private var focusedControl: ControlFocus?

    var body: some View {
        ZStack {
            AppTheme.background
                .ignoresSafeArea()

            if let item = player.currentItem {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 56) {
                        heroSection(item: item)

                        if !player.isRadio && !player.queue.isEmpty {
                            queueSection
                        }
                    }
                    .padding(.horizontal, 80)
                    .padding(.vertical, 64)
                }
            } else {
                VStack(spacing: 28) {
                    EmptyStateView(
                        systemImage: "music.note",
                        title: "Ничего не играет"
                    )
                    Button {
                        dismiss()
                    } label: {
                        Text("Закрыть")
                            .font(.system(size: 24, weight: .semibold))
                            .padding(.horizontal, 36)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(TVPillButtonStyle(isPrimary: true))
                }
            }
        }
        .onAppear {
            focusedControl = .playPause
        }
        .onPlayPauseCommand {
            player.togglePlayPause()
        }
        .onExitCommand {
            dismiss()
        }
    }

    private func heroSection(item: Item) -> some View {
        HStack(alignment: .center, spacing: 64) {
            CoverImageView(item: item, size: 420, cornerRadius: 24)
                .shadow(color: Color.black.opacity(0.55), radius: 32, x: 0, y: 18)

            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 16) {
                    QualityBadge(quality: player.currentQuality)

                    if player.isBuffering {
                        HStack(spacing: 10) {
                            ProgressView()
                                .scaleEffect(0.9)
                            Text("Буферизация…")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    } else if !player.miniPlayerStatusText.isEmpty && !player.isRadio {
                        Text(player.miniPlayerStatusText)
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(item.title)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)

                    if !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.system(size: 22, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                if let errorMessage = player.errorMessage {
                    HStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 20))
                        Text(errorMessage)
                            .font(.system(size: 20, weight: .medium))
                            .lineLimit(2)
                    }
                    .foregroundStyle(Color(hex: 0xFFB4AB))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(AppTheme.badgeLive.opacity(0.22))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                if player.isRadio {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(AppTheme.badgeLive)
                            .frame(width: 14, height: 14)
                        Text("ПРЯМОЙ ЭФИР")
                            .font(.system(size: 22, weight: .bold))
                            .tracking(1.0)
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    .padding(.vertical, 16)
                } else {
                    progressBar
                }

                transportControls
                    .padding(.top, 8)
            }

            Spacer(minLength: 0)
        }
    }

    private var progressFraction: Double {
        guard player.duration > 0, player.currentTime.isFinite else {
            return 0
        }
        return min(1, max(0, player.currentTime / player.duration))
    }

    private var progressBar: some View {
        Button {
            player.togglePlayPause()
        } label: {
            VStack(spacing: 12) {
                GeometryReader { geometry in
                    let width = geometry.size.width
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.2))
                            .frame(height: 10)
                        Capsule()
                            .fill(AppTheme.accent)
                            .frame(width: max(0, width * progressFraction), height: 10)
                    }
                }
                .frame(height: 10)

                HStack {
                    Text(formatDuration(player.currentTime))
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .monospacedDigit()
                    Spacer()
                    Text(formatDuration(player.duration))
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.white.opacity(0.04))
        }
        .buttonStyle(TVScrubberButtonStyle())
        .focused($focusedControl, equals: .scrubber)
        .onMoveCommand { direction in
            switch direction {
            case .left:
                player.seek(by: -15)
            case .right:
                player.seek(by: 15)
            default:
                break
            }
        }
    }

    private var transportControls: some View {
        HStack(spacing: 18) {
            Button {
                player.seek(by: -15)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "gobackward.15")
                        .font(.system(size: 24, weight: .semibold))
                    Text("15 с")
                        .font(.system(size: 18, weight: .semibold))
                }
                .padding(.horizontal, 20)
                .frame(height: 76)
            }
            .buttonStyle(TVPillButtonStyle(cornerRadius: 16))
            .disabled(player.isRadio)

            Button {
                player.previous()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .frame(width: 76, height: 76)
            }
            .buttonStyle(TVPillButtonStyle(cornerRadius: 16))
            .disabled(!player.canGoPrevious)

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 32, weight: .bold))
                    .frame(width: 104, height: 84)
            }
            .buttonStyle(TVPillButtonStyle(isPrimary: true, cornerRadius: 20))
            .focused($focusedControl, equals: .playPause)

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .frame(width: 76, height: 76)
            }
            .buttonStyle(TVPillButtonStyle(cornerRadius: 16))
            .disabled(!player.canGoNext)

            Button {
                player.seek(by: 15)
            } label: {
                HStack(spacing: 6) {
                    Text("15 с")
                        .font(.system(size: 18, weight: .semibold))
                    Image(systemName: "goforward.15")
                        .font(.system(size: 24, weight: .semibold))
                }
                .padding(.horizontal, 20)
                .frame(height: 76)
            }
            .buttonStyle(TVPillButtonStyle(cornerRadius: 16))
            .disabled(player.isRadio)
        }
    }

    private var queueSliceRange: Range<Int> {
        let current = player.currentIndex ?? 0
        let start = min(max(0, current), player.queue.count)
        let end = min(player.queue.count, start + 11)
        return start..<end
    }

    private var queueSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline, spacing: 18) {
                Text("Далее")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                if let index = player.currentIndex {
                    Text("\(index + 1) из \(player.queue.count)")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            LazyVStack(spacing: 10) {
                ForEach(Array(queueSliceRange), id: \.self) { queueIndex in
                    let queueItem = player.queue[queueIndex]
                    let isCurrent = queueIndex == player.currentIndex
                    TrackRowView(
                        indexNumber: queueIndex + 1,
                        item: queueItem,
                        isCurrent: isCurrent,
                        isPlaying: isCurrent && player.isPlaying
                    ) {
                        player.playItemAtQueueIndex(queueIndex)
                    }
                }
            }
        }
    }
}

private struct TVScrubberButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TVScrubberButtonStyleBody(configuration: configuration)
    }
}

private struct TVScrubberButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isFocused ? AppTheme.accent : Color.clear, lineWidth: 2)
            )
            .scaleEffect(isFocused ? 1.02 : 1.0)
            .animation(.easeInOut(duration: 0.14), value: isFocused)
    }
}
