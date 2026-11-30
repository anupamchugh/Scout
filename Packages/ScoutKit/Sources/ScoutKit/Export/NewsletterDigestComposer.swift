import Foundation

/// Source lane for Scout's unified weekly newsletter & idea-hunt digest.
public enum DigestSourceKind: String, CaseIterable, Sendable, Codable {
    case hackerNews = "Hacker News"
    case medium = "Medium"
    case productNewsletter = "Product Newsletter"
}

/// One grounded item ingested by Scout or Feedloom before newsletter composition.
public struct DigestSignalItem: Identifiable, Equatable, Sendable, Codable {
    public let id: String
    public let title: String
    public let url: URL
    public let source: DigestSourceKind
    public let score: Double
    public let whyLine: String
    public let tags: [String]

    public init(
        id: String,
        title: String,
        url: URL,
        source: DigestSourceKind,
        score: Double,
        whyLine: String,
        tags: [String] = []
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.source = source
        self.score = score
        self.whyLine = whyLine
        self.tags = tags
    }
}

/// Deterministic newsletter composer: deduplicates by canonical URL, ranks by score,
/// groups across Hacker News, Medium, and Product Newsletters, and guarantees every link comes from code.
public struct NewsletterDigestComposer: Sendable {
    public init() {}

    public func composeMarkdown(
        issueTitle: String,
        items: [DigestSignalItem],
        maxItemsPerSource: Int = 5
    ) -> (markdown: String, includedCount: Int) {
        // Deduplicate by normalized absolute URL string, keeping the highest-scoring copy.
        var bestByURL: [String: DigestSignalItem] = [:]
        for item in items {
            let key = item.url.absoluteString.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if let existing = bestByURL[key] {
                if item.score > existing.score { bestByURL[key] = item }
            } else {
                bestByURL[key] = item
            }
        }

        let unique = Array(bestByURL.values)
        var lines: [String] = ["# \(issueTitle)", ""]
        var total = 0

        for source in DigestSourceKind.allCases {
            let ranked = unique
                .filter { $0.source == source }
                .sorted { lhs, rhs in
                    if lhs.score != rhs.score { return lhs.score > rhs.score }
                    return lhs.title < rhs.title
                }
                .prefix(maxItemsPerSource)

            guard !ranked.isEmpty else { continue }
            lines.append("## \(source.rawValue)")
            for item in ranked {
                lines.append("- [\(item.title)](\(item.url.absoluteString)) — \(item.whyLine)")
                total += 1
            }
            lines.append("")
        }

        return (lines.joined(separator: "\n"), total)
    }
}
