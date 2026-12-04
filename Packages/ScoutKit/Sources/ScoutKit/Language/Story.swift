import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// One story Scout read: who wrote it, where it came from and what it is about.
/// The value other apps receive by drag, share, paste or Shortcuts (JSON with schema `scout.story.v1`).
public struct Story: Hashable, Sendable, Codable, Identifiable {
    public static let schema = "scout.story.v1"

    public var id: String
    public var title: String
    public var link: URL
    public var writer: Writer
    public var source: Source
    public var published: Date
    public var topics: [String]

    public init(id: String, title: String, link: URL, writer: Writer, source: Source, published: Date, topics: [String] = []) {
        self.id = id
        self.title = title
        self.link = link
        self.writer = writer
        self.source = source
        self.published = published
        self.topics = topics
    }

    /// A feed item read from `source`: its facts only, with the dedupe link.
    public init(_ item: FeedItem, from source: Source) {
        self.init(id: item.guid, title: item.title, link: item.canonicalLink,
                  writer: Writer(name: item.creator, handle: item.handle), source: source,
                  published: item.published, topics: item.categories)
    }

    /// How the story connects to the rest of a library, as a story canvas draws it (Feedloom's Traceshot canvas):
    /// the story came *from* a source, was *written by* a writer and is *about* each topic.
    public enum Strand: Hashable, Sendable, Codable {
        case from(Source)
        case writtenBy(Writer)
        case about(topic: String)
    }

    public var strands: [Strand] {
        [.from(source), .writtenBy(writer)] + topics.map { .about(topic: $0) }
    }

    private enum CodingKeys: String, CodingKey { case schema, id, title, link, writer, source, published, topics }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let schema = try c.decode(String.self, forKey: .schema)
        guard schema == Self.schema else {
            throw DecodingError.dataCorruptedError(forKey: .schema, in: c, debugDescription: "Unknown story schema “\(schema)”; expected “\(Self.schema)”.")
        }
        self.init(id: try c.decode(String.self, forKey: .id), title: try c.decode(String.self, forKey: .title),
                  link: try c.decode(URL.self, forKey: .link), writer: try c.decode(Writer.self, forKey: .writer),
                  source: try c.decode(Source.self, forKey: .source), published: try c.decode(Date.self, forKey: .published),
                  topics: try c.decodeIfPresent([String].self, forKey: .topics) ?? [])
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(Self.schema, forKey: .schema)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(link, forKey: .link)
        try c.encode(writer, forKey: .writer)
        try c.encode(source, forKey: .source)
        try c.encode(published, forKey: .published)
        try c.encode(topics, forKey: .topics)
    }
}

extension Story: Transferable {
    /// The story's JSON for apps that read it (Feedloom's canvas), then its link and its title for everything else.
    public static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
        ProxyRepresentation(exporting: \.link)
        ProxyRepresentation(exporting: \.title)
    }
}
