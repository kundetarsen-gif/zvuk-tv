import SwiftUI
import UIKit

struct TVCardButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 16

    func makeBody(configuration: Configuration) -> some View {
        TVCardButtonStyleBody(
            configuration: configuration,
            cornerRadius: cornerRadius
        )
    }
}

private struct TVCardButtonStyleBody: View {
    let configuration: ButtonStyleConfiguration
    let cornerRadius: CGFloat
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(isFocused ? AppTheme.accent : Color.clear, lineWidth: 3)
            )
            .scaleEffect(configuration.isPressed ? 1.02 : (isFocused ? 1.06 : 1.0))
            .shadow(
                color: isFocused ? AppTheme.accent.opacity(0.35) : Color.black.opacity(0.35),
                radius: isFocused ? 20 : 8,
                x: 0,
                y: isFocused ? 10 : 4
            )
            .animation(.easeInOut(duration: 0.16), value: isFocused)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct TVPillButtonStyle: ButtonStyle {
    var isPrimary: Bool = false
    var isSelected: Bool = false
    var cornerRadius: CGFloat = 14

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
        if isFocused {
            return AppTheme.accent
        }
        if isPrimary {
            return AppTheme.accent.opacity(0.9)
        }
        if isSelected {
            return AppTheme.accent.opacity(0.22)
        }
        return AppTheme.surfaceElevated
    }

    private var foregroundColor: Color {
        if !isEnabled {
            return Color.white.opacity(0.32)
        }
        if isFocused || isPrimary {
            return Color(hex: 0x0A120D)
        }
        if isSelected {
            return AppTheme.accent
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
                        isFocused ? Color.white.opacity(0.6) : (isSelected ? AppTheme.accent.opacity(0.65) : Color.white.opacity(0.08)),
                        lineWidth: isFocused ? 2 : 1
                    )
            )
            .scaleEffect(configuration.isPressed ? 1.01 : (isFocused ? 1.06 : 1.0))
            .shadow(
                color: isFocused ? AppTheme.accent.opacity(0.35) : Color.clear,
                radius: isFocused ? 16 : 0,
                x: 0,
                y: isFocused ? 8 : 0
            )
            .animation(.easeInOut(duration: 0.15), value: isFocused)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct CoverImageView: View {
    let item: Item
    let size: CGFloat
    var cornerRadius: CGFloat = 16

    @State private var loadedImage: UIImage?

    var body: some View {
        ZStack {
            if let image = loadedImage ?? (item.artworkURL.flatMap { ImageCache.shared.cachedImage(for: $0) }) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholderView
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: item.artworkURL) {
            guard let url = item.artworkURL else {
                loadedImage = nil
                return
            }
            if let cached = ImageCache.shared.cachedImage(for: url) {
                loadedImage = cached
                return
            }
            loadedImage = await ImageCache.shared.image(for: url)
        }
    }

    private var placeholderView: some View {
        ZStack {
            LinearGradient(
                colors: [
                    AppTheme.placeholderBackground,
                    Color(hex: 0x0D1F16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if item.kind == .radio {
                VStack(spacing: max(6, size * 0.04)) {
                    Text(item.placeholderLetter)
                        .font(.system(size: size * 0.34, weight: .bold))
                        .foregroundStyle(AppTheme.accent)
                    if size >= 140 {
                        Text(item.title)
                            .font(.system(size: max(16, size * 0.085), weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary.opacity(0.9))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(.horizontal, 16)
                    }
                }
            } else {
                Text(item.placeholderLetter)
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(AppTheme.accent)
            }
        }
    }
}

struct QualityBadge: View {
    let quality: StreamQuality

    private var badgeColor: Color {
        switch quality {
        case .flac:
            return AppTheme.badgeFlac
        case .high:
            return AppTheme.badgeMP3
        case .live:
            return AppTheme.badgeLive
        }
    }

    private var textColor: Color {
        switch quality {
        case .flac, .high:
            return Color(hex: 0x0A120D)
        case .live:
            return .white
        }
    }

    var body: some View {
        Text(quality.badgeTitle)
            .font(.system(size: 16, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(textColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(badgeColor)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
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
    var cardSize: CGFloat = 280
    var showLiveBadge: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                ZStack(alignment: .topTrailing) {
                    CoverImageView(item: item, size: cardSize, cornerRadius: 14)
                    if showLiveBadge {
                        LiveTagBadge()
                            .padding(14)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    } else if !item.kind.russianKindName.isEmpty && !item.playable {
                        Text(item.kind.russianKindName)
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    } else {
                        Text(" ")
                            .font(.system(size: 18))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 14)
                .frame(width: cardSize, alignment: .leading)
            }
            .background(AppTheme.surface)
        }
        .buttonStyle(TVCardButtonStyle(cornerRadius: 16))
    }
}

struct TrackRowView: View {
    let indexNumber: Int
    let item: Item
    let isCurrent: Bool
    let isPlaying: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 24) {
                ZStack {
                    if isCurrent {
                        Image(systemName: isPlaying ? "waveform" : "pause.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(AppTheme.accent)
                    } else {
                        Text("\(indexNumber)")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(AppTheme.textSecondary)
                            .monospacedDigit()
                    }
                }
                .frame(width: 48, alignment: .center)

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.system(size: 24, weight: isCurrent ? .bold : .medium))
                        .foregroundStyle(isCurrent ? AppTheme.accent : AppTheme.textPrimary)
                        .lineLimit(1)
                    if !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.system(size: 19, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 16)

                if isCurrent {
                    Text("Сейчас")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .padding(.horizontal, 24)
            .frame(minHeight: 76)
            .background(isCurrent ? AppTheme.accent.opacity(0.12) : AppTheme.surface)
        }
        .buttonStyle(TVCardButtonStyle(cornerRadius: 14))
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
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 760)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(48)
    }
}
