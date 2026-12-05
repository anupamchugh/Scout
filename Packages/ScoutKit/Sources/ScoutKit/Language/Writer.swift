import Foundation

/// A person Scout finds stories by. The key is the same one decisions and stats use (`FeedItem.authorKey`).
public struct Writer: Hashable, Sendable, Codable, Identifiable {
    public var name: String
    /// The Medium `@handle`, without the `@`; nil for writers on other feeds.
    public var handle: String?

    public init(name: String, handle: String? = nil) {
        self.name = name
        self.handle = handle
    }

    public var id: String { handle ?? "name:\(name)" }

    /// The writer's own Medium feed, when Scout knows their handle.
    public var source: Source? { handle.map(Source.author) }
}
