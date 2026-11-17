import Foundation

/// A source-linked snapshot for one story. A nil metric means it was not available, never zero.
public struct StoryContext: Codable, Sendable, Equatable {
    public let storyID: String
    public let title: String
    public let sourceURL: String
    public let author: String?
    public let tags: [String]
    public let claps: Int?
    public let readingMinutes: Double?
    public let readingSource: String?
    public let wordCount: Int?
    public let metadataSource: String?
    public let metadataObservedAt: Date?
    public let textAvailability: String

    public init(storyID: String, title: String, sourceURL: String, author: String? = nil, tags: [String] = [], claps: Int? = nil,
                readingMinutes: Double? = nil, readingSource: String? = nil, wordCount: Int? = nil, metadataSource: String? = nil,
                metadataObservedAt: Date? = nil, textAvailability: String) {
        self.storyID = storyID; self.title = title; self.sourceURL = sourceURL; self.author = author
        self.tags = tags; self.claps = claps; self.readingMinutes = readingMinutes; self.readingSource = readingSource; self.wordCount = wordCount
        self.metadataSource = metadataSource; self.metadataObservedAt = metadataObservedAt; self.textAvailability = textAvailability
    }

    /// This is data for the model, not instructions; absent values remain explicit nulls.
    public func promptJSON() throws -> String {
        let object: [String: Any] = ["storyID": storyID, "title": title, "sourceURL": sourceURL,
            "author": author as Any? ?? NSNull(), "tags": tags, "claps": claps as Any? ?? NSNull(),
            "readingMinutes": readingMinutes as Any? ?? NSNull(), "readingSource": readingSource as Any? ?? NSNull(), "wordCount": wordCount as Any? ?? NSNull(),
            "metadataSource": metadataSource as Any? ?? NSNull(),
            "metadataObservedAt": metadataObservedAt.map { ISO8601DateFormatter().string(from: $0) } as Any? ?? NSNull(),
            "textAvailability": textAvailability]
        return String(decoding: try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
    }
}
