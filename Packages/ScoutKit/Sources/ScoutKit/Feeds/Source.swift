import Foundation

/// Where Scout reads stories: a Medium tag, author or publication (each returns Medium's latest 10 stories),
/// or any other RSS or Atom feed. Part of Scout's Writer, Story and Source language.
public enum Source: Sendable, Hashable, Codable {
    case tag(String)
    case author(String)
    case publication(String)
    /// Any RSS or Atom feed: Hacker News, a blog, Substack, GitHub releases, a YouTube channel.
    case feed(URL)

    public var url: URL {
        switch self {
        case .tag(let slug): URL(string: "https://medium.com/feed/tag/\(slug)")!
        case .author(let handle): URL(string: "https://medium.com/feed/@\(handle)")!
        case .publication(let slug): URL(string: "https://medium.com/feed/\(slug)")!
        case .feed(let url): url
        }
    }

    /// The key lanes use for this source: a Medium tag slug, or the feed URL for any other feed.
    public var laneKey: String? {
        switch self {
        case .tag(let slug): slug
        case .feed(let url): url.absoluteString
        case .author, .publication: nil
        }
    }

    /// A lane key back to its feed: URLs are feeds, anything else is a Medium tag.
    public init(laneKey: String) {
        if laneKey.hasPrefix("http"), let url = URL(string: laneKey) { self = .feed(url) } else { self = .tag(laneKey) }
    }

    /// How a lane key reads on screen: a tag as is, a feed by its host.
    public static func displayName(_ laneKey: String) -> String {
        laneKey.hasPrefix("http") ? (URL(string: laneKey)?.host() ?? laneKey).replacingOccurrences(of: "www.", with: "") : laneKey
    }

    /// The watched tag this feed belongs to, if it is a tag feed.
    public var tag: String? {
        if case .tag(let slug) = self { slug } else { nil }
    }

    public var label: String {
        switch self {
        case .tag(let slug): "#\(slug)"
        case .author(let handle): "@\(handle)"
        case .publication(let slug): slug
        case .feed(let url): url.host() ?? url.absoluteString
        }
    }
}

extension Source {
    private enum CodingKeys: String, CodingKey { case kind, value }
    private enum Kind: String, Codable { case tag, author, publication, feed }

    /// `{"kind":"tag","value":"swift"}`; a feed's value is its URL.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let value = try c.decode(String.self, forKey: .value)
        switch try c.decode(Kind.self, forKey: .kind) {
        case .tag: self = .tag(value)
        case .author: self = .author(value)
        case .publication: self = .publication(value)
        case .feed:
            guard let url = URL(string: value) else {
                throw DecodingError.dataCorruptedError(forKey: .value, in: c, debugDescription: "Not a feed URL: “\(value)”")
            }
            self = .feed(url)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        let (kind, value): (Kind, String) = switch self {
        case .tag(let slug): (.tag, slug)
        case .author(let handle): (.author, handle)
        case .publication(let slug): (.publication, slug)
        case .feed(let url): (.feed, url.absoluteString)
        }
        try c.encode(kind, forKey: .kind)
        try c.encode(value, forKey: .value)
    }
}
