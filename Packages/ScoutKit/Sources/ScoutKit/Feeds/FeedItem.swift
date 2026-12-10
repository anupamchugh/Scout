//
//  FeedItem.swift
//  ScoutKit
//

import Foundation

/// One item from a Medium RSS feed, holding only what the feed states.
public struct FeedItem: Sendable, Hashable {
    public init(guid: String, title: String, link: URL, creator: String, published: Date, categories: [String],
                snippet: String, wordCount: Int? = nil, imageURL: URL? = nil, contentHTML: String? = nil) {
        self.guid = guid
        self.title = title
        self.link = link
        self.creator = creator
        self.published = published
        self.categories = categories
        self.snippet = snippet
        self.wordCount = wordCount
        self.imageURL = imageURL
        self.contentHTML = contentHTML
    }

    public var guid: String
    public var title: String
    public var link: URL
    public var creator: String
    public var published: Date
    public var categories: [String]
    public var snippet: String
    /// Words in `content:encoded`. Tag feeds carry only a snippet, so this is nil there.
    public var wordCount: Int?
    public var imageURL: URL?
    /// The full article HTML from content:encoded, when the feed carries it.
    public var contentHTML: String? = nil

    /// The `@handle` in the post link. Posts on a publication's custom domain have none.
    public var handle: String? {
        link.pathComponents.first { $0.hasPrefix("@") && $0.count > 1 }.map { String($0.dropFirst()) }
    }

    public var authorKey: String { handle ?? "name:\(creator)" }

    /// The link without tracking parameters (Medium's `?source=`, `utm_*`), `www.` or a fragment: the dedupe key.
    public var canonicalLink: URL { CanonicalURL.canonical(link) }

    /// Reading time from the full text at Medium's 265 words a minute; nil without full text.
    public var readingMinutes: Int? {
        wordCount.map { max(1, Int((Double($0) / 265).rounded(.up))) }
    }
}

public struct FeedDocument: Sendable, Hashable {

    public init(channelImage: URL?, items: [FeedItem]) {
        self.channelImage = channelImage
        self.items = items
    }

    public var channelImage: URL?
    public var items: [FeedItem]
}
