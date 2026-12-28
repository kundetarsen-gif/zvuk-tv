import SwiftUI
import UIKit

struct TVCardButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 20
    var focusScale: CGFloat = 1.05
    var borderWidth: CGFloat = 4

    func makeBody(configuration: Configuration) -> some View {
        TVCardButtonStyleBody(
            configuration: configuration,
            cornerRadius: cornerRadius,
            focusScale: focusScale,
            borderWidth: borderWidth
        )
    }
}

private struct TVCardButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let cornerRadius: CGFloat
    let focusScale: CGFloat
    let borderWidth: CGFloat
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(isFocused ? Color.white : Color.clear, lineWidth: borderWidth)
            )
            .scaleEffect(configuration.isPressed ? max(1.0, focusScale - 0.03) : (isFocused ? focusScale : 1.0))
            .shadow(
                color: isFocused ? Color.black.opacity(0.65) : Color.black.opacity(0.28),
                radius: isFocused ? 24 : 8,
                x: 0,
                y: isFocused ? 12 : 4
            )
            .animation(.easeInOut(duration: 0.16), value: isFocused)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct TVPillButtonStyle: ButtonStyle {
    var isPrimary: Bool = false
    var isSelected: Bool = false
    var cornerRadius: CGFloat = 999

    func makeBody(configuration: Configuration) -> some View {
        TVPillButtonStyleBody(
            configuration: configuration,
            isPrimary: isPrimary,
            isSelected: isSelected,
            cornerRadius: cornerRadius
        )
    }
}

private struct TVPillButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let isPrimary: Bool
    let isSelected: Bool
    let cornerRadius: CGFloat
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled

    private var backgroundColor: Color {
        if !isEnabled {
            return Color.white.opacity(0.08)
        }
        if isPrimary || isSelected {
            return Color.white
        }
        if isFocused {
            return Color.white
        }
        return AppTheme.surfaceCard
    }

    private var foregroundColor: Color {
        if !isEnabled {
            return Color.white.opacity(0.32)
        }
        if isPrimary || isSelected || isFocused {
            return Color.black
        }
        return AppTheme.textPrimary
    }

    var body: some View {
        configuration.label
            .foregroundStyle(foregroundColor)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(
                        isFocused ? Color.white : Color.white.opacity(isPrimary || isSelected ? 0.0 : 0.12),
                        lineWidth: isFocused ? 3 : 1
                    )
            )
            .scaleEffect(configuration.isPressed ? 1.01 : (isFocused ? 1.05 : 1.0))
            .shadow(
                color: isFocused ? Color.white.opacity(0.22) : Color.clear,
                radius: isFocused ? 14 : 0,
                x: 0,
                y: isFocused ? 6 : 0
            )
            .animation(.easeInOut(duration: 0.15), value: isFocused)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct TVIconButtonStyle: ButtonStyle {
    var size: CGFloat = 64
    var isPrimary: Bool = false
    var isActive: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        TVIconButtonStyleBody(
            configuration: configuration,
            size: size,
            isPrimary: isPrimary,
            isActive: isActive
        )
    }
}

private struct TVIconButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let size: CGFloat
    let isPrimary: Bool
    let isActive: Bool
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isEnabled) private var isEnabled

    private var backgroundColor: Color {
        if isPrimary {
            return isEnabled ? Color.white : Color.white.opacity(0.25)
        }
        if isFocused {
            return Color.white.opacity(0.18)
        }
        return Color.clear
    }

    private var foregroundColor: Color {
        if !isEnabled {
            return Color.white.opacity(0.28)
        }
        if isPrimary {
            return Color.black
        }
        if isActive {
            return AppTheme.accent
        }
        return Color.white
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            configuration.label
                .foregroundStyle(foregroundColor)
                .frame(width: size, height: size)
                .background(backgroundColor)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(
                            isFocused ? Color.white : Color.clear,
                            lineWidth: isPrimary ? 4 : 2.5
                        )
                )

            if isActive && !isPrimary {
                Circle()
                    .fill(AppTheme.accent)
                    .frame(width: 6, height: 6)
                    .offset(y: -4)
            }
        }
        .scaleEffect(configuration.isPressed ? 1.0 : (isFocused ? 1.08 : 1.0))
        .shadow(
            color: isFocused ? (isPrimary ? Color.white.opacity(0.35) : Color.black.opacity(0.5)) : Color.clear,
            radius: isFocused ? 14 : 0,
            x: 0,
            y: isFocused ? 6 : 0
        )
        .animation(.easeInOut(duration: 0.14), value: isFocused)
        .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct TVSidebarItemStyle: ButtonStyle {
    var isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        TVSidebarItemStyleBody(configuration: configuration, isSelected: isSelected)
    }
}

private struct TVSidebarItemStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .foregroundStyle(isFocused || isSelected ? Color.white : AppTheme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isFocused ? AppTheme.surfaceCard : (isSelected ? Color.white.opacity(0.06) : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isFocused ? Color.white : Color.clear, lineWidth: 2)
            )
            .scaleEffect(isFocused ? 1.03 : 1.0)
            .animation(.easeInOut(duration: 0.14), value: isFocused)
    }
}

struct TVPlainFocusButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 16

    func makeBody(configuration: Configuration) -> some View {
        TVPlainFocusButtonStyleBody(configuration: configuration, cornerRadius: cornerRadius)
    }
}

private struct TVPlainFocusButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let cornerRadius: CGFloat
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(isFocused ? Color.white : Color.clear, lineWidth: 2.5)
            )
            .scaleEffect(configuration.isPressed ? 1.0 : (isFocused ? 1.03 : 1.0))
            .animation(.easeInOut(duration: 0.14), value: isFocused)
    }
}

struct GeneratedCoverView: View {
    let seed: String
    let title: String
    var size: CGFloat
    var cornerRadius: CGFloat = 20
    var customColorHex: String? = nil
    var showBrandMark: Bool = true

    private var gradientColors: (Color, Color, Color) {
        if let hex = customColorHex, let base = Color(hexString: hex) {
            return (base, base.opacity(0.75), Color(hex: 0x0B0B0D))
        }
        let hash = stableFNV1aHash(seed.isEmpty ? title : seed)
        let index = Int(hash % UInt64(AppTheme.coverGradients.count))
        return AppTheme.coverGradients[index]
    }

    private var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return "Звук"
        }
        if trimmed.count > 22 {
            return String(trimmed.prefix(21)).trimmingCharacters(in: .whitespaces) + "…"
        }
        return trimmed
    }

    private var titleFontSize: CGFloat {
        max(12, min(36, size * 0.12))
    }

    private var contentPadding: CGFloat {
        max(8, size * 0.085)
    }

    var body: some View {
        let palette = gradientColors
        ZStack(alignment: .bottomLeading) {
            Color(hex: 0x0F0F12)

            LinearGradient(
                colors: [palette.0, palette.1, palette.2],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [Color.white.opacity(0.28), Color.clear],
                center: UnitPoint(x: 0.85, y: 0.15),
                startRadius: 0,
                endRadius: size * 0.85
            )

            RadialGradient(
                colors: [palette.0.opacity(0.45), Color.clear],
                center: UnitPoint(x: 0.15, y: 0.9),
                startRadius: 0,
                endRadius: size * 0.7
            )

            if size >= 90 {
                VStack(alignment: .leading, spacing: 8) {
                    if showBrandMark {
                        HStack(spacing: 6) {
                            Image(systemName: "waveform")
                                .font(.system(size: max(12, size * 0.07), weight: .bold))
                            if size >= 180 {
                                Text("Звук")
                                    .font(.system(size: max(14, size * 0.065), weight: .bold))
                            }
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Color.white.opacity(0.92))
                    }

                    Spacer(minLength: 8)

                    Text(displayTitle)
                        .font(.system(size: titleFontSize, weight: .bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(3)
                        .minimumScaleFactor(0.75)
                        .multilineTextAlignment(.leading)
                        .shadow(color: Color.black.opacity(0.35), radius: 6, x: 0, y: 2)
                }
                .padding(contentPadding)
                .frame(width: size, height: size, alignment: .leading)
            } else if showBrandMark && size >= 64 {
                VStack(spacing: 0) {
                    HStack {
                        Image(systemName: "waveform")
                            .font(.system(size: max(11, size * 0.24), weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.92))
                        Spacer(minLength: 0)
                    }
                    Spacer(minLength: 0)
                }
                .padding(contentPadding)
            } else {
                Image(systemName: "waveform")
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

struct CoverImageView: View {
    let item: Item
    let size: CGFloat
    var cornerRadius: CGFloat = 20

    @State private var loadedImage: UIImage?

    var body: some View {
        ZStack {
            if item.kind == .radio {
                GeneratedCoverView(
                    seed: item.id,
                    title: item.radioDisplayLabel,
                    size: size,
                    cornerRadius: cornerRadius,
                    customColorHex: item.color
                )
            } else if let image = loadedImage ?? (item.artworkURL.flatMap { ImageCache.shared.cachedImage(for: $0) }) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                GeneratedCoverView(
                    seed: "\(item.id)|\(item.title)",
                    title: item.title,
                    size: size,
                    cornerRadius: cornerRadius
                )
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: item.artworkURL) {
            guard item.kind != .radio, let url = item.artworkURL else {
                loadedImage = nil
                return
            }
            if let cached = ImageCache.shared.cachedImage(for: url) {
                loadedImage = cached
                return
            }
            loadedImage = nil
            let fetched = await ImageCache.shared.image(for: url)
            if !Task.isCancelled {
                loadedImage = fetched
            }
        }
    }
}

struct QualityBadge: View {
    let quality: StreamQuality

    var body: some View {
        Group {
            switch quality {
            case .flac:
                Text(quality.badgeTitle)
                    .font(.system(size: 16, weight: .bold))
                    .tracking(0.4)
                    .foregroundStyle(Color(hex: 0x0A120D))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        LinearGradient(
                            colors: [AppTheme.badgeHiFiStart, AppTheme.badgeHiFiEnd],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            case .high:
                Text(quality.badgeTitle)
                    .font(.system(size: 16, weight: .bold))
                    .tracking(0.4)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(AppTheme.badgeMP3)
            case .live:
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 7, height: 7)
                    Text(quality.badgeTitle)
                        .font(.system(size: 15, weight: .bold))
                        .tracking(0.6)
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(AppTheme.badgeLive)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct QualityBitrateView: View {
    let quality: StreamQuality
    let bitrateKbps: Int?

    var body: some View {
        HStack(spacing: 10) {
            QualityBadge(quality: quality)
            if quality != .live, let bitrateKbps, bitrateKbps > 0 {
                Text("\(bitrateKbps) кбит/с")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .monospacedDigit()
            }
        }
    }
}

struct LiveTagBadge: View {
    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color.white)
                .frame(width: 8, height: 8)
            Text("LIVE")
                .font(.system(size: 15, weight: .bold))
                .tracking(0.8)
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(AppTheme.badgeLive)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct MediaCardView: View {
    let item: Item
    var cardSize: CGFloat = 300
    var showLiveBadge: Bool = false
    var fallbackSubtitle: String? = nil
    let action: () -> Void

    private var subtitleText: String {
        if !item.subtitle.isEmpty {
            return item.subtitle
        }
        if let fallbackSubtitle, !fallbackSubtitle.isEmpty {
            return fallbackSubtitle
        }
        if !item.kind.russianKindName.isEmpty && !item.playable {
            return item.kind.russianKindName
        }
        return " "
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                ZStack(alignment: .topTrailing) {
                    CoverImageView(item: item, size: cardSize, cornerRadius: 20)
                    if showLiveBadge {
                        LiveTagBadge()
                            .padding(14)
                    }
                }
                .frame(width: cardSize, height: cardSize)

                VStack(alignment: .leading, spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text(subtitleText)
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }
                .frame(width: cardSize, alignment: .leading)
            }
            .padding(6)
        }
        .buttonStyle(MediaCardButtonStyle(artworkSize: cardSize, isPlayable: item.playable))
    }
}

private struct MediaCardButtonStyle: ButtonStyle {
    let artworkSize: CGFloat
    let isPlayable: Bool

    func makeBody(configuration: Configuration) -> some View {
        MediaCardButtonStyleBody(
            configuration: configuration,
            artworkSize: artworkSize,
            isPlayable: isPlayable
        )
    }
}

private struct MediaCardButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let artworkSize: CGFloat
    let isPlayable: Bool
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .overlay(alignment: .top) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(isFocused ? Color.white : Color.clear, lineWidth: 4)

                    if isFocused {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 88, height: 88)
                            .shadow(color: Color.black.opacity(0.4), radius: 16, x: 0, y: 8)
                            .overlay(
                                Image(systemName: isPlayable ? "play.fill" : "chevron.right")
                                    .font(.system(size: isPlayable ? 34 : 32, weight: .bold))
                                    .foregroundStyle(Color.black)
                                    .offset(x: isPlayable ? 3 : 2)
                            )
                    }
                }
                .frame(width: artworkSize, height: artworkSize)
                .padding(.top, 6)
            }
            .scaleEffect(configuration.isPressed ? 1.01 : (isFocused ? 1.05 : 1.0))
            .shadow(
                color: isFocused ? Color.black.opacity(0.6) : Color.clear,
                radius: isFocused ? 24 : 0,
                x: 0,
                y: isFocused ? 14 : 0
            )
            .animation(.easeInOut(duration: 0.16), value: isFocused)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct TrackRowView: View {
    let indexNumber: Int
    let item: Item
    let isCurrent: Bool
    let isPlaying: Bool
    var showGreenDotForCurrent: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 22) {
                ZStack {
                    if isCurrent {
                        if showGreenDotForCurrent {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(AppTheme.accent)
                                    .frame(width: 10, height: 10)
                                Image(systemName: isPlaying ? "waveform" : "pause.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(AppTheme.accent)
                            }
                        } else {
                            Image(systemName: isPlaying ? "waveform" : "pause.fill")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(AppTheme.accent)
                        }
                    } else {
                        Text("\(indexNumber)")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .monospacedDigit()
                    }
                }
                .frame(width: 52, alignment: .center)

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.system(size: 24, weight: isCurrent ? .semibold : .medium))
                        .foregroundStyle(isCurrent ? AppTheme.accent : AppTheme.textPrimary)
                        .lineLimit(1)
                    if !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    } else if item.kind == .chapter || item.kind == .episode {
                        Text(item.kind.russianKindName)
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 80)
            }
            .padding(.horizontal, 24)
            .frame(height: 84)
        }
        .buttonStyle(TrackRowButtonStyle(isCurrent: isCurrent, isPlaying: isPlaying))
    }
}

private struct TrackRowButtonStyle: ButtonStyle {
    let isCurrent: Bool
    let isPlaying: Bool

    func makeBody(configuration: Configuration) -> some View {
        TrackRowButtonStyleBody(
            configuration: configuration,
            isCurrent: isCurrent,
            isPlaying: isPlaying
        )
    }
}

private struct TrackRowButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let isCurrent: Bool
    let isPlaying: Bool
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isFocused ? AppTheme.rowFocused : (isCurrent ? Color.white.opacity(0.05) : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isFocused ? Color.white.opacity(0.28) : Color.clear, lineWidth: 2)
            )
            .overlay(alignment: .trailing) {
                if isFocused {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 44, height: 44)
                        .overlay(
                            Image(systemName: isCurrent && isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(Color.black)
                                .offset(x: isCurrent && isPlaying ? 0 : 1.5)
                        )
                        .padding(.trailing, 24)
                }
            }
            .scaleEffect(configuration.isPressed ? 1.0 : (isFocused ? 1.02 : 1.0))
            .animation(.easeInOut(duration: 0.14), value: isFocused)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct ErrorStateView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 56, weight: .regular))
                .foregroundStyle(AppTheme.textSecondary)
            Text(message)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 780)
            Button(action: onRetry) {
                Text("Повторить")
                    .font(.system(size: 24, weight: .semibold))
                    .padding(.horizontal, 36)
                    .padding(.vertical, 14)
            }
            .buttonStyle(TVPillButtonStyle(isPrimary: true))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(48)
    }
}

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: systemImage)
                .font(.system(size: 56, weight: .regular))
                .foregroundStyle(AppTheme.textSecondary)
            Text(title)
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 780)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(48)
    }
}

extension View {
    @ViewBuilder
    func playlistItemContextMenu(
        item: Item,
        canRemove: Bool = false,
        onAddToPlaylist: @escaping () -> Void,
        onAddBookToPlaylist: (() -> Void)? = nil,
        onRemove: (() -> Void)? = nil
    ) -> some View {
        let canAddItem = item.playable && item.kind != .radio
        let canAddBook = item.kind == .book && onAddBookToPlaylist != nil
        let showRemove = canRemove && onRemove != nil
        if canAddItem || canAddBook || showRemove {
            self.contextMenu {
                if canAddItem {
                    Button(action: onAddToPlaylist) {
                        Label("Добавить в плейлист…", systemImage: "plus.circle")
                    }
                }
                if canAddBook, let onAddBookToPlaylist {
                    Button(action: onAddBookToPlaylist) {
                        Label("Добавить книгу в плейлист…", systemImage: "plus.circle")
                    }
                }
                if showRemove, let onRemove {
                    Button(role: .destructive, action: onRemove) {
                        Label("Убрать из плейлиста", systemImage: "minus.circle")
                    }
                }
            }
        } else {
            self
        }
    }
}
