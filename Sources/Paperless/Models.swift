import Foundation
import SwiftUI

struct Page<T: Decodable>: Decodable {
    let count: Int
    let next: String?
    let results: [T]
}

struct SearchHit: Decodable {
    let score: Double?
    let highlights: String?
    let rank: Int?
}

struct Document: Decodable, Identifiable, Hashable {
    let id: Int
    let title: String
    let content: String?
    let created: String?
    let added: String?
    let correspondent: Int?
    let documentType: Int?
    let tags: [Int]
    let archiveSerialNumber: Int?
    let originalFileName: String?
    let pageCount: Int?
    let mimeType: String?
    let searchHit: SearchHit?

    enum CodingKeys: String, CodingKey {
        case id, title, content, created, added, correspondent, tags
        case documentType = "document_type"
        case archiveSerialNumber = "archive_serial_number"
        case originalFileName = "original_file_name"
        case pageCount = "page_count"
        case mimeType = "mime_type"
        case searchHit = "__search_hit__"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? "Ohne Titel"
        content = try? c.decodeIfPresent(String.self, forKey: .content)
        created = try? c.decodeIfPresent(String.self, forKey: .created)
        added = try? c.decodeIfPresent(String.self, forKey: .added)
        correspondent = try? c.decodeIfPresent(Int.self, forKey: .correspondent)
        documentType = try? c.decodeIfPresent(Int.self, forKey: .documentType)
        tags = (try? c.decodeIfPresent([Int].self, forKey: .tags)) ?? []
        archiveSerialNumber = try? c.decodeIfPresent(Int.self, forKey: .archiveSerialNumber)
        originalFileName = try? c.decodeIfPresent(String.self, forKey: .originalFileName)
        pageCount = try? c.decodeIfPresent(Int.self, forKey: .pageCount)
        mimeType = try? c.decodeIfPresent(String.self, forKey: .mimeType)
        searchHit = try? c.decodeIfPresent(SearchHit.self, forKey: .searchHit)
    }

    // Compare displayed fields too, so SwiftUI refreshes rows when a search adds highlights.
    static func == (lhs: Document, rhs: Document) -> Bool {
        lhs.id == rhs.id && lhs.title == rhs.title && lhs.tags == rhs.tags
            && lhs.correspondent == rhs.correspondent && lhs.documentType == rhs.documentType
            && lhs.created == rhs.created && lhs.content == rhs.content
            && lhs.searchHit?.highlights == rhs.searchHit?.highlights
    }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    private static let dayParser: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func parseDay(_ s: String?) -> Date? {
        guard let s, s.count >= 10 else { return nil }
        return dayParser.date(from: String(s.prefix(10)))
    }

    var createdDate: Date? { Self.parseDay(created) }
    var addedDate: Date? { Self.parseDay(added) }
}

struct Tag: Decodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let color: String?
    let textColor: String?
    let isInboxTag: Bool
    let documentCount: Int?

    enum CodingKeys: String, CodingKey {
        case id, name, color
        case textColor = "text_color"
        case isInboxTag = "is_inbox_tag"
        case documentCount = "document_count"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = (try? c.decode(String.self, forKey: .name)) ?? "?"
        color = try? c.decodeIfPresent(String.self, forKey: .color)
        textColor = try? c.decodeIfPresent(String.self, forKey: .textColor)
        isInboxTag = (try? c.decodeIfPresent(Bool.self, forKey: .isInboxTag)) ?? false
        documentCount = try? c.decodeIfPresent(Int.self, forKey: .documentCount)
    }

    var swiftColor: Color { color.flatMap(Color.init(hex:)) ?? .accentColor }
    var swiftTextColor: Color { textColor.flatMap(Color.init(hex:)) ?? .white }
}

/// Correspondents and document types share the same shape.
struct NamedObject: Decodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let documentCount: Int?

    enum CodingKeys: String, CodingKey {
        case id, name
        case documentCount = "document_count"
    }
}

struct PaperlessTask: Decodable {
    let taskId: String?
    let status: String
    let result: String?
    let relatedDocument: Int?

    enum CodingKeys: String, CodingKey {
        case status, result
        case taskId = "task_id"
        case relatedDocument = "related_document"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        taskId = try? c.decodeIfPresent(String.self, forKey: .taskId)
        status = (try? c.decode(String.self, forKey: .status)) ?? "UNKNOWN"
        result = try? c.decodeIfPresent(String.self, forKey: .result)
        if let i = try? c.decodeIfPresent(Int.self, forKey: .relatedDocument) {
            relatedDocument = i
        } else if let s = try? c.decodeIfPresent(String.self, forKey: .relatedDocument) {
            relatedDocument = Int(s)
        } else {
            relatedDocument = nil
        }
    }
}

enum SidebarItem: Hashable {
    case all
    case inbox
    case tag(Int)
    case correspondent(Int)
    case documentType(Int)
}

enum SearchMode: String, CaseIterable, Identifiable {
    case fullText
    case titleContent

    var id: String { rawValue }
    var label: String {
        switch self {
        case .fullText: L("Volltext", "Full text")
        case .titleContent: L("Titel & Inhalt", "Title & content")
        }
    }
}

enum SortOrder: String, CaseIterable, Identifiable {
    case relevance
    case createdDesc
    case createdAsc
    case addedDesc
    case title

    var id: String { rawValue }
    var label: String {
        switch self {
        case .relevance: L("Relevanz", "Relevance")
        case .createdDesc: L("Ausgestellt (neueste zuerst)", "Created (newest first)")
        case .createdAsc: L("Ausgestellt (älteste zuerst)", "Created (oldest first)")
        case .addedDesc: L("Hinzugefügt (neueste zuerst)", "Added (newest first)")
        case .title: L("Titel", "Title")
        }
    }

    func ordering(hasFullTextQuery: Bool) -> String? {
        switch self {
        case .relevance: hasFullTextQuery ? nil : "-created"
        case .createdDesc: "-created"
        case .createdAsc: "created"
        case .addedDesc: "-added"
        case .title: "title"
        }
    }
}

struct DocumentQuery {
    var text: String
    var mode: SearchMode
    var filter: SidebarItem
    var sort: SortOrder

    var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var queryItems: [URLQueryItem] {
        var items: [URLQueryItem] = []
        let t = trimmedText
        let fullText = mode == .fullText && !t.isEmpty
        if !t.isEmpty {
            switch mode {
            case .fullText: items.append(.init(name: "query", value: Self.prepareFullText(t)))
            case .titleContent: items.append(.init(name: "title_content__icontains", value: t))
            }
        }
        switch filter {
        case .all: break
        case .inbox: items.append(.init(name: "is_in_inbox", value: "true"))
        case .tag(let id): items.append(.init(name: "tags__id__all", value: "\(id)"))
        case .correspondent(let id): items.append(.init(name: "correspondent__id", value: "\(id)"))
        case .documentType(let id): items.append(.init(name: "document_type__id", value: "\(id)"))
        }
        if let o = sort.ordering(hasFullTextQuery: fullText) {
            items.append(.init(name: "ordering", value: o))
        }
        return items
    }

    /// Makes search-as-you-type work: the word currently being typed becomes a prefix search
    /// ("Rechn" finds "Rechnung"), unless the user is already writing query syntax.
    static func prepareFullText(_ t: String) -> String {
        guard let last = t.split(separator: " ").last, last.count >= 2 else { return t }
        let plainWord = last.allSatisfy { $0.isLetter || $0.isNumber }
        let isOperator = ["AND", "OR", "NOT"].contains(String(last))
        if plainWord && !isOperator && !t.hasSuffix(" ") { return t + "*" }
        return t
    }

    /// Plain search words, used to highlight hits in the PDF preview.
    static func highlightTerms(_ t: String) -> [String] {
        t.split(whereSeparator: { $0.isWhitespace })
            .map { String($0) }
            .filter { !$0.contains(":") && !["AND", "OR", "NOT"].contains($0) }
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "*\"()+-~?")) }
            .filter { $0.count >= 2 }
    }
}

extension Color {
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(
            red: Double((v >> 16) & 0xFF) / 255,
            green: Double((v >> 8) & 0xFF) / 255,
            blue: Double(v & 0xFF) / 255
        )
    }
}

enum Highlight {
    /// Turns Paperless' search highlight HTML (`<span class="match">…</span>`) into styled text.
    static func attributed(_ html: String) -> AttributedString {
        var result = AttributedString()
        var rest = Substring(html)
        let open = "<span class=\"match\">"
        while let r = rest.range(of: open) {
            result += AttributedString(clean(rest[..<r.lowerBound]))
            rest = rest[r.upperBound...]
            if let end = rest.range(of: "</span>") {
                var match = AttributedString(clean(rest[..<end.lowerBound]))
                match.inlinePresentationIntent = .stronglyEmphasized
                match.foregroundColor = .primary
                result += match
                rest = rest[end.upperBound...]
            }
        }
        result += AttributedString(clean(rest))
        return result
    }

    static func clean(_ s: Substring) -> String {
        var t = String(s)
        t = t.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (k, v) in ["&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&#x27;": "'"] {
            t = t.replacingOccurrences(of: k, with: v)
        }
        return t.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }
}
