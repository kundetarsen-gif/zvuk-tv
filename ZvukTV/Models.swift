import Foundation
import UIKit

enum ItemKind: String, Codable, Hashable {
    case track
    case release
    case playlist
    case book
    case podcast
    case episode
    case chapter
    case radio
    case unknown

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = (try? container.decode(String.self)) ?? ""
        self = ItemKind(rawValue: rawValue) ?? .unknown
    }

    var isCollection: Bool {
        switch self {
        case .release, .playlist, .book, .podcast:
            return true
        case .track, .episode, .chapter, .radio, .unknown:
            return false
        }
    }

    var collectionEndpointPath: String? {
        switch self {
        case .release:
            return "/api/release"
        case .playlist:
            return "/api/playlist"
        case .book:
            return "/api/book"
        case .podcast:
            return "/api/podcast"
        case .track, .episode, .chapter, .radio, .unknown:
            return nil
        }
    }

    var supportsFlac: Bool {
        self == .track
    }

    var russianKindName: String {
        switch self {
        case .track:
            return "Трек"
        case .release:
            return "Альбом"
        case .playlist:
            return "Плейлист"
        case .book:
            return "Аудиокнига"
        case .podcast:
            return "Подкаст"
        case .episode:
            return "Выпуск"
        case .chapter:
            return "Глава"
        case .radio:
            return "Радио"
        case .unknown:
            return ""
        }
    }
}

struct Item: Codable, Hashable, Identifiable {
    let kind: ItemKind
    let id: String
    let title: String
    let subtitle: String
    let image: String
    let playable: Bool

    enum CodingKeys: String, CodingKey {
        case kind
        case id
        case title
        case subtitle
        case image
        case playable
    }

    init(
        kind: ItemKind,
        id: String,
        title: String,
        subtitle: String = "",
        image: String = "",
        playable: Bool = false
    ) {
        self.kind = kind
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.image = image
        self.playable = playable
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.kind = (try? container.decode(ItemKind.self, forKey: .kind)) ?? .unknown
        self.id = try container.decode(String.self, forKey: .id)
        self.title = (try? container.decode(String.self, forKey: .title)) ?? ""
        self.subtitle = (try? container.decode(String.self, forKey: .subtitle)) ?? ""
        self.image = (try? container.decode(String.self, forKey: .image)) ?? ""
        self.playable = (try? container.decode(Bool.self, forKey: .playable)) ?? false
    }

    var artworkURL: URL? {
        if kind == .radio {
            return nil
        }
        let trimmed = image.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }
        guard trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") else {
            return nil
        }
        let resolved = trimmed.replacingOccurrences(of: "{size}", with: "600")
        return URL(string: resolved)
    }

    var placeholderLetter: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else {
            return "♪"
        }
        return String(first).uppercased()
    }
}

struct SearchGroup: Codable, Hashable, Identifiable {
    let name: String
    let items: [Item]

    var id: String { name }

    var playableItems: [Item] {
        items.filter(\.playable)
    }
}

struct SearchResponse: Codable {
    let groups: [SearchGroup]
}

struct ItemsResponse: Codable {
    let items: [Item]
}

struct APIErrorResponse: Codable {
    let error: String
}

enum StreamQuality: String, Equatable {
    case flac
    case high
    case live

    var queryValue: String {
        switch self {
        case .flac:
            return "flac"
        case .high:
            return "high"
        case .live:
            return ""
        }
    }

    var badgeTitle: String {
        switch self {
        case .flac:
            return "FLAC"
        case .high:
            return "MP3 320"
        case .live:
            return "ПРЯМОЙ ЭФИР"
        }
    }
}

enum PlaybackStatus: Equatable {
    case idle
    case buffering
    case playing
    case paused
    case ended
    case error(String)
}

@MainActor
final class ImageCache {
    static let shared = ImageCache()

    private let maxEntries = 150
    private var storage: [String: UIImage] = [:]
    private var insertionOrder: [String] = []
    private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]
    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = Config.requestTimeout
        configuration.timeoutIntervalForResource = Config.requestTimeout
        self.session = URLSession(configuration: configuration)
    }

    func cachedImage(for url: URL) -> UIImage? {
        storage[url.absoluteString]
    }

    func image(for url: URL) async -> UIImage? {
        let key = url.absoluteString
        if let cached = storage[key] {
            return cached
        }
        if let existingTask = inFlightTasks[key] {
            return await existingTask.value
        }

        let session = self.session
        let task = Task<UIImage?, Never> {
            do {
                let (data, response) = try await session.data(from: url)
                guard let httpResponse = response as? HTTPURLResponse,
                      (200...299).contains(httpResponse.statusCode),
                      let image = UIImage(data: data) else {
                    return nil
                }
                return image
            } catch {
                return nil
            }
        }

        inFlightTasks[key] = task
        let result = await task.value
        inFlightTasks[key] = nil

        if let result {
            store(result, forKey: key)
        }
        return result
    }

    private func store(_ image: UIImage, forKey key: String) {
        if storage[key] == nil {
            insertionOrder.append(key)
        }
        storage[key] = image

        while insertionOrder.count > maxEntries {
            let evictedKey = insertionOrder.removeFirst()
            storage.removeValue(forKey: evictedKey)
        }
    }
}

func formatDuration(_ seconds: TimeInterval) -> String {
    guard seconds.isFinite, !seconds.isNaN, seconds > 0 else {
        return "0:00"
    }
    let totalSeconds = Int(seconds.rounded(.down))
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let remainingSeconds = totalSeconds % 60
    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, remainingSeconds)
    }
    return String(format: "%d:%02d", minutes, remainingSeconds)
}

func russianPlural(count: Int, one: String, few: String, many: String) -> String {
    let absCount = abs(count)
    let mod100 = absCount % 100
    let mod10 = absCount % 10
    let word: String
    if mod100 >= 11 && mod100 <= 14 {
        word = many
    } else if mod10 == 1 {
        word = one
    } else if mod10 >= 2 && mod10 <= 4 {
        word = few
    } else {
        word = many
    }
    return "\(count) \(word)"
}
