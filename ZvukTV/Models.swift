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

    var playlistItemKindValue: String {
        switch self {
        case .chapter:
            return "chapter"
        case .episode:
            return "episode"
        case .track, .release, .playlist, .book, .podcast, .radio, .unknown:
            return "track"
        }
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
    let color: String?
    let label: String?

    enum CodingKeys: String, CodingKey {
        case kind
        case id
        case title
        case subtitle
        case image
        case playable
        case color
        case label
    }

    init(
        kind: ItemKind,
        id: String,
        title: String,
        subtitle: String = "",
        image: String = "",
        playable: Bool = false,
        color: String? = nil,
        label: String? = nil
    ) {
        self.kind = kind
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.image = image
        self.playable = playable
        self.color = color
        self.label = label
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.kind = (try? container.decode(ItemKind.self, forKey: .kind)) ?? .unknown
        self.id = try container.decode(String.self, forKey: .id)
        self.title = (try? container.decode(String.self, forKey: .title)) ?? ""
        self.subtitle = (try? container.decode(String.self, forKey: .subtitle)) ?? ""
        self.image = (try? container.decode(String.self, forKey: .image)) ?? ""
        self.playable = (try? container.decode(Bool.self, forKey: .playable)) ?? false
        self.color = try? container.decodeIfPresent(String.self, forKey: .color)
        self.label = try? container.decodeIfPresent(String.self, forKey: .label)
    }

    var artworkURL: URL? {
        if kind == .radio {
            return nil
        }
        let trimmed = image.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.lowercased().hasPrefix("https://") else {
            return nil
        }
        let resolved = trimmed.replacingOccurrences(of: "{size}", with: "600")
        return URL(string: resolved)
    }

    var radioDisplayLabel: String {
        if let label {
            let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return trimmed
            }
        }
        return title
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

struct HomeSection: Codable, Hashable, Identifiable {
    let title: String
    let items: [Item]

    var id: String { title }

    var playableItems: [Item] {
        items.filter(\.playable)
    }

    enum CodingKeys: String, CodingKey {
        case title
        case items
    }

    init(title: String, items: [Item]) {
        self.title = title
        self.items = items
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.title = (try? container.decode(String.self, forKey: .title)) ?? ""
        self.items = (try? container.decode([Item].self, forKey: .items)) ?? []
    }
}

struct HomeResponse: Codable {
    let sections: [HomeSection]

    enum CodingKeys: String, CodingKey {
        case sections
    }

    init(sections: [HomeSection] = []) {
        self.sections = sections
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.sections = (try? container.decode([HomeSection].self, forKey: .sections)) ?? []
    }
}

struct CollectionDestination: Hashable {
    let item: Item
    let editable: Bool
}

struct PlaylistCreatedResponse: Codable {
    let id: String
    let name: String

    enum CodingKeys: String, CodingKey {
        case id
        case name
    }

    init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let stringID = try? container.decode(String.self, forKey: .id) {
            self.id = stringID
        } else if let intID = try? container.decode(Int.self, forKey: .id) {
            self.id = String(intID)
        } else {
            self.id = ""
        }
        self.name = (try? container.decode(String.self, forKey: .name)) ?? ""
    }
}

struct PlaylistMutationResponse: Codable {
    let id: String?
    let removed: String?
    let deleted: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case removed
        case deleted
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let strID = try? container.decodeIfPresent(String.self, forKey: .id) {
            self.id = strID
        } else if let intID = try? container.decodeIfPresent(Int.self, forKey: .id) {
            self.id = String(intID)
        } else {
            self.id = nil
        }
        if let strRemoved = try? container.decodeIfPresent(String.self, forKey: .removed) {
            self.removed = strRemoved
        } else if let intRemoved = try? container.decodeIfPresent(Int.self, forKey: .removed) {
            self.removed = String(intRemoved)
        } else {
            self.removed = nil
        }
        self.deleted = try? container.decodeIfPresent(Bool.self, forKey: .deleted)
    }
}

struct VideosResponse: Codable {
    let title: String
    let cards: [VideoStreamCard]

    enum CodingKeys: String, CodingKey {
        case title
        case cards
    }

    init(title: String = "Атмосферные видеопотоки", cards: [VideoStreamCard] = []) {
        self.title = title
        self.cards = cards
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.title = (try? container.decode(String.self, forKey: .title)) ?? "Атмосферные видеопотоки"
        self.cards = (try? container.decode([VideoStreamCard].self, forKey: .cards)) ?? []
    }
}

struct VideoStreamCard: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let description: String
    let titleImage: String
    let bgColor: String
    let videoUrl: String
    let audioUrl: String
    let playlistId: String?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case description
        case titleImage
        case bgColor
        case videoUrl
        case audioUrl
        case playlistId
    }

    init(
        id: String,
        title: String,
        description: String = "",
        titleImage: String = "",
        bgColor: String = "",
        videoUrl: String = "",
        audioUrl: String = "",
        playlistId: String? = nil
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.titleImage = titleImage
        self.bgColor = bgColor
        self.videoUrl = videoUrl
        self.audioUrl = audioUrl
        self.playlistId = playlistId
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let stringID = try? container.decode(String.self, forKey: .id) {
            self.id = stringID
        } else if let intID = try? container.decode(Int.self, forKey: .id) {
            self.id = String(intID)
        } else {
            self.id = UUID().uuidString
        }
        self.title = (try? container.decode(String.self, forKey: .title)) ?? ""
        self.description = (try? container.decode(String.self, forKey: .description)) ?? ""
        self.titleImage = (try? container.decode(String.self, forKey: .titleImage)) ?? ""
        self.bgColor = (try? container.decode(String.self, forKey: .bgColor)) ?? ""
        self.videoUrl = (try? container.decode(String.self, forKey: .videoUrl)) ?? ""
        self.audioUrl = (try? container.decode(String.self, forKey: .audioUrl)) ?? ""
        if let strPlaylistID = try? container.decodeIfPresent(String.self, forKey: .playlistId) {
            self.playlistId = strPlaylistID
        } else if let intPlaylistID = try? container.decodeIfPresent(Int.self, forKey: .playlistId) {
            self.playlistId = String(intPlaylistID)
        } else {
            self.playlistId = nil
        }
    }

    var imageURL: URL? {
        let trimmed = titleImage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.hasPrefix("https://") else {
            return nil
        }
        return URL(string: trimmed)
    }

    var videoMediaURL: URL? {
        let trimmed = videoUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.hasPrefix("https://") || trimmed.hasPrefix("http://") else {
            return nil
        }
        return URL(string: trimmed)
    }

    var audioMediaURL: URL? {
        let trimmed = audioUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.hasPrefix("https://") || trimmed.hasPrefix("http://") else {
            return nil
        }
        return URL(string: trimmed)
    }
}

struct LyricsResponse: Codable {
    let result: LyricsResult?
}

struct LyricsResult: Codable {
    let lyrics: String?
    let type: String?
    let translation: String?
}

struct LyricLine: Identifiable, Hashable {
    let id: Int
    let time: TimeInterval?
    let text: String
    let isSpacer: Bool
}

func parseLyrics(_ raw: String) -> [LyricLine] {
    let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n")
    let rawLines = normalized.components(separatedBy: "\n")
    var result: [LyricLine] = []
    var nextID = 0

    for rawLine in rawLines {
        var working = rawLine.trimmingCharacters(in: .whitespaces)
        var parsedTime: TimeInterval?

        while working.hasPrefix("["), let closeBracket = working.firstIndex(of: "]") {
            let tagContent = String(working[working.index(after: working.startIndex)..<closeBracket])
            if let time = parseLyricTimestamp(tagContent) {
                if parsedTime == nil {
                    parsedTime = time
                }
                let afterBracket = working.index(after: closeBracket)
                working = String(working[afterBracket...]).trimmingCharacters(in: .whitespaces)
            } else {
                break
            }
        }

        if working.isEmpty {
            if let last = result.last, !last.isSpacer {
                result.append(LyricLine(id: nextID, time: nil, text: "", isSpacer: true))
                nextID += 1
            }
        } else {
            result.append(LyricLine(id: nextID, time: parsedTime, text: working, isSpacer: false))
            nextID += 1
        }
    }

    while result.last?.isSpacer == true {
        result.removeLast()
    }

    return result
}

private func parseLyricTimestamp(_ tag: String) -> TimeInterval? {
    let parts = tag.split(separator: ":")
    guard parts.count == 2,
          let minutes = Double(parts[0]),
          let seconds = Double(parts[1]),
          minutes >= 0,
          seconds >= 0,
          minutes.isFinite,
          seconds.isFinite else {
        return nil
    }
    return minutes * 60.0 + seconds
}

enum RepeatMode: String, Equatable {
    case off
    case all
    case one

    var next: RepeatMode {
        switch self {
        case .off:
            return .all
        case .all:
            return .one
        case .one:
            return .off
        }
    }

    var systemImage: String {
        switch self {
        case .one:
            return "repeat.1"
        case .off, .all:
            return "repeat"
        }
    }

    var isActive: Bool {
        self != .off
    }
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
            return "HiFi"
        case .high:
            return "320"
        case .live:
            return "LIVE"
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

func stableFNV1aHash(_ text: String) -> UInt64 {
    var hash: UInt64 = 14695981039346656037
    for byte in text.utf8 {
        hash ^= UInt64(byte)
        hash = hash &* 1099511628211
    }
    return hash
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

func formatRemainingDuration(current: TimeInterval, total: TimeInterval) -> String {
    guard total.isFinite, !total.isNaN, total > 0 else {
        return "-0:00"
    }
    let safeCurrent = (current.isFinite && !current.isNaN && current > 0) ? current : 0
    let remaining = max(0, total - safeCurrent)
    return "-\(formatDuration(remaining))"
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
