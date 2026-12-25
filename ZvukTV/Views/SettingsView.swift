import SwiftUI

struct SettingsView: View {
    @AppStorage(Config.preferFlacStorageKey) private var preferFlac: Bool = true
    @State private var serverStatus: ServerStatus = .checking

    private enum ServerStatus {
        case checking
        case online
        case offline
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 36) {
                Text("Настройки")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)

                qualitySection
                serverSection
                aboutSection
            }
            .padding(.horizontal, 60)
            .padding(.top, 12)
            .padding(.bottom, 60)
            .frame(maxWidth: 1120, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task {
            await checkServer()
        }
    }

    private var qualitySection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Качество звука")
                .font(.system(size: 26, weight: .semibold))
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
        .padding(30)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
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
                    Text(title)
                        .font(.system(size: 24, weight: .bold))
                }
                Text(subtitle)
                    .font(.system(size: 18, weight: .regular))
                    .opacity(0.85)
                    .multilineTextAlignment(.leading)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(TVPillButtonStyle(isSelected: isSelected, cornerRadius: 16))
    }

    private var serverSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Сервер")
                .font(.system(size: 26, weight: .semibold))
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
                        .padding(.horizontal, 30)
                        .padding(.vertical, 14)
                }
                .buttonStyle(TVPillButtonStyle())
            }
        }
        .padding(30)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("О приложении")
                .font(.system(size: 26, weight: .semibold))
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
        .padding(30)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func checkServer() async {
        serverStatus = .checking
        let isOnline = await APIClient.shared.checkServerAvailability()
        serverStatus = isOnline ? .online : .offline
    }
}
