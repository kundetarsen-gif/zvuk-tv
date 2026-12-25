import SwiftUI

struct SettingsView: View {
    var bottomPadding: CGFloat = 60

    @AppStorage(Config.preferFlacStorageKey) private var preferFlac: Bool = true
    @AppStorage(Config.backgroundPlaybackStorageKey) private var backgroundPlayback: Bool = true
    @State private var serverStatus: ServerStatus = .checking

    private enum ServerStatus {
        case checking
        case online
        case offline
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 32) {
                Text("Настройки")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                qualitySection
                backgroundPlaybackSection
                serverSection
                aboutSection
            }
            .padding(.horizontal, 48)
            .padding(.top, 12)
            .padding(.bottom, bottomPadding)
            .frame(maxWidth: 1120, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task {
            await checkServer()
        }
    }

    private var qualitySection: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Качество звука")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            HStack(spacing: 24) {
                qualityOptionButton(
                    title: "Максимум (FLAC)",
                    subtitle: "FLAC для треков, авто-откат на MP3 320 при ошибке",
                    isSelected: preferFlac
                ) {
                    preferFlac = true
                }

                qualityOptionButton(
                    title: "MP3 320",
                    subtitle: "Стабильный поток 320 кбит/с для всех записей",
                    isSelected: !preferFlac
                ) {
                    preferFlac = false
                }
            }
        }
        .padding(32)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func qualityOptionButton(
        title: String,
        subtitle: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textSecondary)
                    Text(title)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                }
                Text(subtitle)
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? AppTheme.surfaceElevated : AppTheme.surfaceCard)
            )
        }
        .buttonStyle(TVCardButtonStyle(cornerRadius: 18, focusScale: 1.03, borderWidth: 3))
    }

    private var backgroundPlaybackSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Воспроизведение")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            Button {
                backgroundPlayback.toggle()
            } label: {
                HStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Играть в фоне")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("При сворачивании приложения музыка продолжает играть")
                            .font(.system(size: 18, weight: .regular))
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    Spacer(minLength: 16)

                    HStack(spacing: 14) {
                        Text(backgroundPlayback ? "Вкл" : "Выкл")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(backgroundPlayback ? AppTheme.accent : AppTheme.textSecondary)

                        ZStack(alignment: backgroundPlayback ? .trailing : .leading) {
                            Capsule()
                                .fill(backgroundPlayback ? AppTheme.accent : Color.white.opacity(0.2))
                                .frame(width: 68, height: 38)
                            Circle()
                                .fill(Color.white)
                                .frame(width: 30, height: 30)
                                .padding(4)
                        }
                        .animation(.easeInOut(duration: 0.16), value: backgroundPlayback)
                    }
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(AppTheme.surfaceCard)
                )
            }
            .buttonStyle(TVCardButtonStyle(cornerRadius: 18, focusScale: 1.02, borderWidth: 3))
        }
        .padding(32)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var serverSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Сервер")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Config.baseURL.absoluteString)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)

                    HStack(spacing: 10) {
                        switch serverStatus {
                        case .checking:
                            ProgressView()
                                .scaleEffect(0.8)
                            Text("Проверка подключения…")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(AppTheme.textSecondary)
                        case .online:
                            Circle()
                                .fill(AppTheme.accent)
                                .frame(width: 12, height: 12)
                            Text("Сервер доступен")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(AppTheme.accent)
                        case .offline:
                            Circle()
                                .fill(AppTheme.badgeLive)
                                .frame(width: 12, height: 12)
                            Text("Сервер недоступен")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(AppTheme.badgeLive)
                        }
                    }
                }

                Spacer(minLength: 16)

                Button {
                    Task { await checkServer() }
                } label: {
                    Text("Проверить")
                        .font(.system(size: 22, weight: .semibold))
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                }
                .buttonStyle(TVPillButtonStyle())
            }
        }
        .padding(32)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("О приложении")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            HStack {
                Text("Звук (ZvukTV)")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("Версия \(Config.appVersion)")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .padding(32)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func checkServer() async {
        serverStatus = .checking
        let isOnline = await APIClient.shared.checkServerAvailability()
        serverStatus = isOnline ? .online : .offline
    }
}
