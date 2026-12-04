//
//  Robots.swift
//  ScoutKit
//
//  Each site's robots.txt, read once a day per host: Scout skips paths the `*` group disallows and waits out
//  `Crawl-delay` and HTTP 429/503 `Retry-After` before asking the same host again.
//

import Foundation

/// The `User-agent: *` rules of one robots.txt. Longest matching rule wins; `*` and a trailing `$` work as in RFC 9309.
public struct Robots: Sendable, Equatable {
    struct Rule: Sendable, Equatable {
        let allow: Bool
        let pattern: String
    }

    var rules: [Rule] = []
    public var crawlDelay: TimeInterval?

    public init(_ text: String) {
        var inStarGroup = false
        var lastWasAgent = false
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            if key == "user-agent" {
                // Consecutive User-agent lines share one group.
                inStarGroup = (lastWasAgent && inStarGroup) || value == "*"
                lastWasAgent = true
                continue
            }
            lastWasAgent = false
            guard inStarGroup else { continue }
            switch key {
            case "disallow" where !value.isEmpty: rules.append(Rule(allow: false, pattern: value))
            case "allow" where !value.isEmpty: rules.append(Rule(allow: true, pattern: value))
            case "crawl-delay": crawlDelay = TimeInterval(value)
            default: break
            }
        }
    }

    /// Whether the `*` group lets a crawler fetch `path` (with its query).
    public func allows(_ path: String) -> Bool {
        let best = rules.filter { Self.matches($0.pattern, path) }
            .max { $0.pattern.count != $1.pattern.count ? $0.pattern.count < $1.pattern.count : !$0.allow }
        return best?.allow ?? true
    }

    static func matches(_ pattern: String, _ path: String) -> Bool {
        let anchored = pattern.hasSuffix("$")
        let pieces = (anchored ? String(pattern.dropLast()) : pattern).components(separatedBy: "*")
        var rest = Substring(path)
        for (index, piece) in pieces.enumerated() {
            if index == 0 {
                guard rest.hasPrefix(piece) else { return false }
                rest = rest.dropFirst(piece.count)
            } else if piece.isEmpty {
                continue
            } else if index == pieces.count - 1 && anchored {
                return rest.hasSuffix(piece)
            } else {
                guard let range = rest.range(of: piece) else { return false }
                rest = rest[range.upperBound...]
            }
        }
        return !anchored || rest.isEmpty || pieces.last == ""
    }
}

/// Per-host robots rules and pacing, shared by every feed fetch.
public actor HostPolicy {
    public static let shared = HostPolicy()

    public enum Refusal: Error, Equatable, CustomStringConvertible {
        case disallowed(String)
        public var description: String {
            switch self { case .disallowed(let host): "robots.txt on \(host) disallows this feed" }
        }
    }

    private var robots: [String: (fetched: Date, rules: Robots)] = [:]
    private var nextAllowed: [String: Date] = [:]
    private let session: URLSession
    /// Longer waits than this skip the fetch rather than hold up a refresh.
    private let maxWait: TimeInterval

    public init(session: URLSession = .shared, maxWait: TimeInterval = 10) {
        self.session = session
        self.maxWait = maxWait
    }

    /// Waits for the host's turn and checks its robots.txt. Throws when the site disallows the path or asked
    /// Scout to wait longer than `maxWait`.
    public func admit(_ url: URL) async throws {
        guard let host = url.host()?.lowercased() else { return }
        let rules = await rules(for: url)
        let path = url.path().isEmpty ? "/" : url.path() + (url.query().map { "?\($0)" } ?? "")
        guard rules.allows(path) else { throw Refusal.disallowed(host) }
        let now = Date.now
        let turn = max(now, nextAllowed[host] ?? now)
        let wait = turn.timeIntervalSince(now)
        guard wait <= maxWait else { throw FeedError.http(429) }
        nextAllowed[host] = turn.addingTimeInterval(rules.crawlDelay ?? 0)
        if wait > 0 { try await Task.sleep(for: .seconds(wait)) }
    }

    /// Records a 429 or 503: the host is skipped until its `Retry-After` (default five minutes) has passed.
    public func backOff(_ url: URL, retryAfter: String?) {
        guard let host = url.host()?.lowercased() else { return }
        let seconds = retryAfter.flatMap(TimeInterval.init) ?? 300
        nextAllowed[host] = Date.now.addingTimeInterval(seconds)
    }

    private func rules(for url: URL) async -> Robots {
        guard let host = url.host()?.lowercased(), let scheme = url.scheme else { return Robots("") }
        if let cached = robots[host], Date.now.timeIntervalSince(cached.fetched) < 86_400 { return cached.rules }
        var rules = Robots("")
        if let robotsURL = URL(string: "\(scheme)://\(host)/robots.txt"),
           let (data, response) = try? await session.data(for: URLRequest(url: robotsURL, timeoutInterval: 10)),
           (response as? HTTPURLResponse)?.statusCode == 200, let text = String(data: data, encoding: .utf8) {
            rules = Robots(text)
        }
        robots[host] = (.now, rules)
        return rules
    }
}
