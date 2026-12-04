//
//  FeedClient.swift
//  ScoutKit
//

import Foundation

public enum FeedError: Error, Equatable {
    case http(Int)
}

/// Fetches Medium RSS feeds and Hacker News searches, a few at a time, within each site's robots.txt and rate limits.
public struct FeedClient: Sendable {
    public init(session: URLSession = .shared, maxConcurrent: Int = 6, policy: HostPolicy? = .shared) {
        self.session = session
        self.maxConcurrent = maxConcurrent
        self.policy = policy
    }

    public var session: URLSession = .shared
    /// robots.txt and per-host pacing; nil skips both (tests with a stubbed session).
    public var policy: HostPolicy? = .shared
    /// Requests in flight at once; the rest wait their turn in the task group.
    public var maxConcurrent = 6

    public struct Report: Sendable {

        public init(items: [FeedSource: [FeedItem]] = [:], channelImages: [FeedSource: URL] = [:], failures: [FeedSource: String] = [:]) {
            self.items = items
            self.channelImages = channelImages
            self.failures = failures
        }

        public var items: [FeedSource: [FeedItem]] = [:]
        public var channelImages: [FeedSource: URL] = [:]
        public var failures: [FeedSource: String] = [:]
    }

    @concurrent
    public func fetch(_ source: FeedSource) async throws -> [FeedItem] {
        try await fetchDocument(source).items
    }

    @concurrent
    public func fetchDocument(_ source: FeedSource) async throws -> FeedDocument {
        // Hacker News feeds read through the public search API (no crawl delay, points and text included).
        let search = HNSearch.Query(feed: source.url)
        let url = search?.url ?? source.url
        try await policy?.admit(url)
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue(search == nil ? "application/rss+xml" : "application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            if http.statusCode == 429 || http.statusCode == 503 {
                await policy?.backOff(url, retryAfter: http.value(forHTTPHeaderField: "Retry-After"))
            }
            throw FeedError.http(http.statusCode)
        }
        if search != nil { return FeedDocument(channelImage: nil, items: try HNSearch.parse(data)) }
        return try RSSParser.parseDocument(data)
    }

    @concurrent
    public func fetchAll(_ sources: [FeedSource]) async -> Report {
        await withTaskGroup(of: (FeedSource, Result<FeedDocument, any Error>).self) { group in
            var queue = sources.makeIterator()
            for _ in 0..<maxConcurrent {
                guard let source = queue.next() else { break }
                group.addTask { await Self.load(source, with: self) }
            }
            var report = Report()
            for await (source, result) in group {
                switch result {
                case .success(let document):
                    report.items[source] = document.items
                    report.channelImages[source] = document.channelImage
                case .failure(let error): report.failures[source] = String(describing: error)
                }
                if let next = queue.next() {
                    group.addTask { await Self.load(next, with: self) }
                }
            }
            return report
        }
    }

    private static func load(_ source: FeedSource, with client: FeedClient) async -> (FeedSource, Result<FeedDocument, any Error>) {
        do { return (source, .success(try await client.fetchDocument(source))) }
        catch { return (source, .failure(error)) }
    }
}
