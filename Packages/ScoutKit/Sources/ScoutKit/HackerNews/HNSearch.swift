//
//  HNSearch.swift
//  ScoutKit
//
//  Hacker News through the public Algolia HN Search API (hn.algolia.com/api, no key, 10,000 requests an hour
//  per address). Its hits become ordinary feed items keyed by the HN item link, so they store, dedupe and
//  enrich exactly like the news.ycombinator.com RSS feeds they replace. news.ycombinator.com asks crawlers to wait
//  30 seconds between requests; the API has no such limit, so the RSS feeds are read through it.
//

import Foundation

public enum HNSearch {

    public enum Query: Sendable, Hashable {
        case frontPage
        case showHN
        /// Stories matching the words, newest first.
        case keyword(String)

        public var url: URL {
            var parts = URLComponents(string: "https://hn.algolia.com/api/v1/")!
            switch self {
            case .frontPage:
                parts.path += "search"
                parts.queryItems = [URLQueryItem(name: "tags", value: "front_page")]
            case .showHN:
                parts.path += "search_by_date"
                parts.queryItems = [URLQueryItem(name: "tags", value: "show_hn")]
            case .keyword(let words):
                parts.path += "search_by_date"
                parts.queryItems = [URLQueryItem(name: "query", value: words), URLQueryItem(name: "tags", value: "story")]
            }
            parts.queryItems?.append(URLQueryItem(name: "hitsPerPage", value: "30"))
            return parts.url!
        }

        /// The search behind a feed address: HN's own RSS feeds, or a search API URL; nil for any other feed.
        public init?(feed: URL) {
            switch (feed.host()?.lowercased(), feed.path()) {
            case ("news.ycombinator.com", "/rss"), ("news.ycombinator.com", "/news"): self = .frontPage
            case ("news.ycombinator.com", "/showrss"), ("news.ycombinator.com", "/show"): self = .showHN
            case ("hn.algolia.com", _):
                let items = URLComponents(url: feed, resolvingAgainstBaseURL: false)?.queryItems ?? []
                let tags = items.first { $0.name == "tags" }?.value ?? ""
                if let words = items.first(where: { $0.name == "query" })?.value, !words.isEmpty {
                    self = .keyword(words)
                } else if tags.contains("show_hn") {
                    self = .showHN
                } else {
                    self = .frontPage
                }
            default: return nil
            }
        }
    }

    private struct Response: Decodable {
        struct Hit: Decodable {
            let objectID: String
            let title: String?
            let url: String?
            let created_at_i: Int?
            let story_text: String?
        }
        let hits: [Hit]
    }

    /// Stories with a title. The HN writer is left blank: `enrichHackerNews` fills it from the item, as for RSS.
    public static func parse(_ data: Data) throws -> [FeedItem] {
        try JSONDecoder().decode(Response.self, from: data).hits.compactMap { hit in
            guard let title = hit.title, !title.isEmpty, let id = Int(hit.objectID) else { return nil }
            let permalink = HackerNewsLink.permalink(forItem: id)
            return FeedItem(guid: permalink.absoluteString, title: title,
                            link: hit.url.flatMap(URL.init(string:)) ?? permalink, creator: "",
                            published: Date(timeIntervalSince1970: TimeInterval(hit.created_at_i ?? 0)), categories: [],
                            snippet: HNTextCleaner.plainText(fromHTML: hit.story_text))
        }
    }
}
