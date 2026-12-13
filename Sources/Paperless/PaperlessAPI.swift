import Foundation
import UniformTypeIdentifiers

enum APIError: LocalizedError {
    case invalidURL
    case unauthorized
    case http(Int, String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL: L("Die Server-Adresse ist ungültig.", "The server address is not valid.")
        case .unauthorized: L("Zugriff verweigert – bitte Zugangsdaten bzw. API-Token prüfen.", "Access denied. Please check your credentials or API token.")
        case .http(let code, let body): L("Serverfehler \(code)", "Server error \(code)") + (body.isEmpty ? "" : ": \(body)")
        case .invalidResponse: L("Unerwartete Antwort vom Server.", "Unexpected response from the server.")
        }
    }
}

/// Thin client for the Paperless-ngx REST API.
struct PaperlessAPI: Sendable, Equatable {
    /// Normalized server address without trailing slash, e.g. `https://paperless.local`.
    let baseURL: String
    let token: String

    static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        // No fixed API version: newer servers reject old versions with 406, so we take the
        // server's default. The models decode leniently across versions.
        config.httpAdditionalHeaders = ["Accept": "application/json"]
        config.urlCache = URLCache(memoryCapacity: 64 << 20, diskCapacity: 512 << 20)
        return URLSession(configuration: config)
    }()

    static func normalize(_ raw: String) -> String? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if !s.contains("://") { s = "https://" + s }
        while s.hasSuffix("/") { s.removeLast() }
        if s.hasSuffix("/api") { s.removeLast(4) }
        guard let url = URL(string: s), url.host() != nil else { return nil }
        return s
    }

    // MARK: Plumbing

    private func url(_ path: String, _ query: [URLQueryItem] = []) throws -> URL {
        guard var c = URLComponents(string: baseURL + path) else { throw APIError.invalidURL }
        if !query.isEmpty {
            c.queryItems = query
            // `+` would otherwise be read as a space by the server.
            c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let u = c.url else { throw APIError.invalidURL }
        return u
    }

    private func request(_ path: String, _ query: [URLQueryItem] = []) throws -> URLRequest {
        var r = URLRequest(url: try url(path, query))
        r.setValue("Token \(token)", forHTTPHeaderField: "Authorization")
        return r
    }

    @discardableResult
    private static func check(_ data: Data, _ response: URLResponse) throws -> HTTPURLResponse {
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        if http.statusCode == 401 || http.statusCode == 403 { throw APIError.unauthorized }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(decoding: data.prefix(300), as: UTF8.self)
            throw APIError.http(http.statusCode, body)
        }
        return http
    }

    private func send(_ r: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await Self.session.data(for: r)
        return (data, try Self.check(data, response))
    }

    private func get<T: Decodable>(_ path: String, _ query: [URLQueryItem] = []) async throws -> T {
        let (data, _) = try await send(try request(path, query))
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.invalidResponse
        }
    }

    private func getAll<T: Decodable>(_ path: String) async throws -> [T] {
        var all: [T] = []
        var page = 1
        while true {
            let p: Page<T> = try await get(path, [
                .init(name: "page_size", value: "1000"),
                .init(name: "page", value: "\(page)"),
            ])
            all += p.results
            guard p.next != nil, !p.results.isEmpty else { break }
            page += 1
        }
        return all
    }

    // MARK: Auth

    static func fetchToken(baseURL: String, username: String, password: String) async throws -> String {
        guard let url = URL(string: baseURL + "/api/token/") else { throw APIError.invalidURL }
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        func enc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s }
        r.httpBody = Data("username=\(enc(username))&password=\(enc(password))".utf8)
        let (data, response) = try await session.data(for: r)
        if let http = response as? HTTPURLResponse, http.statusCode == 400 {
            throw APIError.unauthorized
        }
        try check(data, response)
        struct TokenResponse: Decodable { let token: String }
        guard let t = try? JSONDecoder().decode(TokenResponse.self, from: data) else {
            throw APIError.invalidResponse
        }
        return t.token
    }

    /// Throws if the server is unreachable or the token is not accepted.
    func verify() async throws {
        let _: Page<Document> = try await get("/api/documents/", [.init(name: "page_size", value: "1")])
    }

    // MARK: Documents

    func documents(_ q: DocumentQuery, page: Int, pageSize: Int = 50) async throws -> Page<Document> {
        var items: [URLQueryItem] = [
            .init(name: "page", value: "\(page)"),
            .init(name: "page_size", value: "\(pageSize)"),
            .init(name: "truncate_content", value: "true"),
        ]
        items += q.queryItems
        return try await get("/api/documents/", items)
    }

    func document(id: Int) async throws -> Document {
        try await get("/api/documents/\(id)/")
    }

    func thumbnail(id: Int) async throws -> Data {
        try await send(try request("/api/documents/\(id)/thumb/")).0
    }

    /// Archived (OCR'd) PDF if available, otherwise the original file.
    func preview(id: Int) async throws -> (data: Data, mimeType: String?) {
        let (data, http) = try await send(try request("/api/documents/\(id)/preview/"))
        return (data, http.mimeType)
    }

    func download(id: Int, original: Bool = false) async throws -> (data: Data, filename: String) {
        var r = try request("/api/documents/\(id)/download/", original ? [.init(name: "original", value: "true")] : [])
        r.timeoutInterval = 120
        let (data, http) = try await send(r)
        let disposition = http.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        let ext = http.mimeType.flatMap { UTType(mimeType: $0)?.preferredFilenameExtension } ?? "pdf"
        return (data, Self.filename(fromDisposition: disposition) ?? L("Dokument-\(id).\(ext)", "Document-\(id).\(ext)"))
    }

    static func filename(fromDisposition header: String) -> String? {
        var name: String?
        if let r = header.range(of: "filename*=") {
            var v = String(header[r.upperBound...])
            if let semi = v.firstIndex(of: ";") { v = String(v[..<semi]) }
            if let q = v.range(of: "''") { v = String(v[q.upperBound...]) }
            name = v.removingPercentEncoding
        }
        if name == nil, let r = header.range(of: "filename=") {
            var v = String(header[r.upperBound...])
            if let semi = v.firstIndex(of: ";") { v = String(v[..<semi]) }
            name = v.trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
        }
        guard let n = name?.trimmingCharacters(in: .whitespaces), !n.isEmpty else { return nil }
        return n.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
    }

    func webURL(documentID: Int) -> URL? {
        URL(string: "\(baseURL)/documents/\(documentID)/details")
    }

    // MARK: Metadata

    func tags() async throws -> [Tag] { try await getAll("/api/tags/") }
    func correspondents() async throws -> [NamedObject] { try await getAll("/api/correspondents/") }
    func documentTypes() async throws -> [NamedObject] { try await getAll("/api/document_types/") }

    // MARK: Upload

    /// Uploads a file to the consumer. Returns the task id to poll.
    func upload(file: URL, title: String?, correspondent: Int?, documentType: Int?, tags: [Int]) async throws -> String {
        var r = try request("/api/documents/post_document/")
        r.httpMethod = "POST"
        r.timeoutInterval = 600
        let boundary = "PaperlessBoundary-\(UUID().uuidString)"
        r.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func append(_ s: String) { body.append(Data(s.utf8)) }
        func field(_ name: String, _ value: String) {
            append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n")
        }
        if let title, !title.isEmpty { field("title", title) }
        if let correspondent { field("correspondent", "\(correspondent)") }
        if let documentType { field("document_type", "\(documentType)") }
        for t in tags { field("tags", "\(t)") }

        let fileData = try Data(contentsOf: file)
        let mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        let name = file.lastPathComponent.replacingOccurrences(of: "\"", with: "'")
        append("--\(boundary)\r\nContent-Disposition: form-data; name=\"document\"; filename=\"\(name)\"\r\nContent-Type: \(mime)\r\n\r\n")
        body.append(fileData)
        append("\r\n--\(boundary)--\r\n")

        let (data, response) = try await Self.session.upload(for: r, from: body)
        try Self.check(data, response)
        if let id = try? JSONDecoder().decode(String.self, from: data) { return id }
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: CharacterSet(charactersIn: "\" \n"))
    }

    func task(id: String) async throws -> PaperlessTask? {
        let tasks: [PaperlessTask] = try await get("/api/tasks/", [.init(name: "task_id", value: id)])
        return tasks.first
    }
}
