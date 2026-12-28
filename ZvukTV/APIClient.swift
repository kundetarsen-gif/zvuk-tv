import Foundation

enum APIError: LocalizedError {
    case emptyQuery
    case unsupportedCollection
    case networkUnavailable
    case serverError(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .emptyQuery:
            return "Введите запрос для поиска"
        case .unsupportedCollection:
            return "Неподдерживаемый тип коллекции"
        case .networkUnavailable:
            return "Нет связи с сервером. Проверьте, что macmini включён и в той же Wi-Fi"
        case .serverError(let message):
            return message
        case .invalidResponse:
            return "Сервер вернул некорректный ответ"
        }
    }
}

final class APIClient: Sendable {
    static let shared = APIClient()

    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = Config.requestTimeout
        configuration.timeoutIntervalForResource = Config.requestTimeout
        self.session = URLSession(configuration: configuration)
    }

    func search(query: String) async throws -> [SearchGroup] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw APIError.emptyQuery
        }
        let url = makeURL(path: "/api/search", queryItems: [
            URLQueryItem(name: "q", value: trimmed)
        ])
        let response: SearchResponse = try await request(url: url)
        return response.groups
    }

    func myPlaylists() async throws -> [Item] {
        let url = makeURL(path: "/api/my")
        let response: ItemsResponse = try await request(url: url)
        return response.items
    }

    func collection(kind: ItemKind, id: String) async throws -> [Item] {
        guard let path = kind.collectionEndpointPath else {
            throw APIError.unsupportedCollection
        }
        let url = makeURL(path: path, queryItems: [
            URLQueryItem(name: "id", value: id)
        ])
        let response: ItemsResponse = try await request(url: url)
        return response.items
    }

    func radioStations() async throws -> [Item] {
        let url = makeURL(path: "/api/radio")
        let response: ItemsResponse = try await request(url: url)
        return response.items
    }

    func fetchVideos() async throws -> VideosResponse {
        let url = makeURL(path: "/api/videos")
        return try await request(url: url)
    }

    func fetchHome() async throws -> [HomeSection] {
        let url = makeURL(path: "/api/home")
        let response: HomeResponse = try await request(url: url)
        return response.sections
    }

    func createPlaylist(name: String) async throws -> PlaylistCreatedResponse {
        struct CreatePlaylistBody: Encodable {
            let name: String
        }
        return try await postJSON(
            path: "/api/playlist/create",
            body: CreatePlaylistBody(name: name)
        )
    }

    func addToPlaylist(playlistId: String, itemId: String, kind: String = "track") async throws {
        struct AddItemBody: Encodable {
            let playlistId: String
            let itemId: String
            let kind: String
        }
        let _: PlaylistMutationResponse = try await postJSON(
            path: "/api/playlist/add",
            body: AddItemBody(playlistId: playlistId, itemId: itemId, kind: kind)
        )
    }

    func addBookToPlaylist(playlistId: String, bookId: String) async throws -> Int {
        struct AddBookBody: Encodable {
            let playlistId: String
            let bookId: String
        }
        struct AddBookResponse: Decodable {
            let added: Int
        }
        let response: AddBookResponse = try await postJSON(
            path: "/api/playlist/add_book",
            body: AddBookBody(playlistId: playlistId, bookId: bookId)
        )
        return response.added
    }

    func removeFromPlaylist(playlistId: String, itemId: String, kind: String = "track") async throws {
        struct RemoveItemBody: Encodable {
            let playlistId: String
            let itemId: String
            let kind: String
        }
        let _: PlaylistMutationResponse = try await postJSON(
            path: "/api/playlist/remove",
            body: RemoveItemBody(playlistId: playlistId, itemId: itemId, kind: kind)
        )
    }

    func deletePlaylist(id: String) async throws {
        struct DeletePlaylistBody: Encodable {
            let playlistId: String
        }
        let _: PlaylistMutationResponse = try await postJSON(
            path: "/api/playlist/delete",
            body: DeletePlaylistBody(playlistId: id)
        )
    }

    func fetchLyrics(id: String) async throws -> LyricsResult? {
        let url = makeURL(path: "/api/lyrics", queryItems: [
            URLQueryItem(name: "id", value: id)
        ])
        let response: LyricsResponse = try await request(url: url)
        return response.result
    }

    func checkServerAvailability() async -> Bool {
        let url = makeURL(path: "/api/radio")
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "GET"
        urlRequest.timeoutInterval = Config.requestTimeout
        do {
            let (_, response) = try await session.data(for: urlRequest)
            guard let httpResponse = response as? HTTPURLResponse else {
                return false
            }
            return httpResponse.statusCode == 200
        } catch {
            return false
        }
    }

    func streamURL(id: String, quality: StreamQuality) -> URL {
        let qualityValue = quality == .flac ? StreamQuality.flac.queryValue : StreamQuality.high.queryValue
        return makeURL(path: "/stream", queryItems: [
            URLQueryItem(name: "id", value: id),
            URLQueryItem(name: "q", value: qualityValue)
        ])
    }

    func radioURL(id: String) -> URL {
        makeURL(path: "/radio", queryItems: [
            URLQueryItem(name: "id", value: id)
        ])
    }

    private func makeURL(path: String, queryItems: [URLQueryItem] = []) -> URL {
        guard var components = URLComponents(url: Config.baseURL, resolvingAgainstBaseURL: false) else {
            return Config.baseURL.appendingPathComponent(path)
        }
        components.path = path
        components.queryItems = queryItems.isEmpty ? nil : queryItems
        return components.url ?? Config.baseURL.appendingPathComponent(path)
    }

    private func request<T: Decodable>(url: URL) async throws -> T {
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "GET"
        urlRequest.timeoutInterval = Config.requestTimeout

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw APIError.networkUnavailable
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        let decoder = JSONDecoder()
        guard (200...299).contains(httpResponse.statusCode) else {
            if let apiError = try? decoder.decode(APIErrorResponse.self, from: data),
               !apiError.error.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw APIError.serverError(apiError.error)
            }
            throw APIError.serverError("Ошибка сервера (код \(httpResponse.statusCode))")
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.invalidResponse
        }
    }

    private func postJSON<Body: Encodable, Response: Decodable>(path: String, body: Body) async throws -> Response {
        let url = makeURL(path: path)
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = Config.requestTimeout
        urlRequest.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")

        do {
            urlRequest.httpBody = try JSONEncoder().encode(body)
        } catch {
            throw APIError.invalidResponse
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw APIError.networkUnavailable
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        let decoder = JSONDecoder()
        guard (200...299).contains(httpResponse.statusCode) else {
            if let apiError = try? decoder.decode(APIErrorResponse.self, from: data),
               !apiError.error.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw APIError.serverError(apiError.error)
            }
            throw APIError.serverError("Ошибка сервера (код \(httpResponse.statusCode))")
        }

        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw APIError.invalidResponse
        }
    }
}
