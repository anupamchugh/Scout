import Foundation
import Testing
@testable import ScoutKit

struct NewsletterDigestComposerTests {
    @Test func deduplicatesByURLAndGroupsAcrossHNMediumAndNewsletters() throws {
        let composer = NewsletterDigestComposer()
        let items = [
            DigestSignalItem(
                id: "1",
                title: "Swift 6 Actors in Production",
                url: try #require(URL(string: "https://example.com/swift-actors/")),
                source: .hackerNews,
                score: 92,
                whyLine: "Explains structured concurrency pitfalls in real iOS apps."
            ),
            DigestSignalItem(
                id: "2",
                title: "Duplicate lower-score copy",
                url: try #require(URL(string: "https://example.com/swift-actors")),
                source: .hackerNews,
                score: 40,
                whyLine: "Duplicate should be dropped."
            ),
            DigestSignalItem(
                id: "3",
                title: "Designing On-Device Vision Coaches",
                url: try #require(URL(string: "https://medium.com/example/vision-coach")),
                source: .medium,
                score: 88,
                whyLine: "Shows how One Euro smoothing stabilizes hand tracking."
            ),
            DigestSignalItem(
                id: "4",
                title: "Lenny-style Retention Breakdown",
                url: try #require(URL(string: "https://newsletter.example.com/retention")),
                source: .productNewsletter,
                score: 85,
                whyLine: "Compares first-session onboarding flows across mobile apps."
            ),
        ]

        let result = composer.composeMarkdown(issueTitle: "Weekly Signal #1", items: items)
        #expect(result.includedCount == 3)
        #expect(result.markdown.contains("## Hacker News"))
        #expect(result.markdown.contains("## Medium"))
        #expect(result.markdown.contains("## Product Newsletter"))
        #expect(result.markdown.contains("Swift 6 Actors in Production"))
        #expect(!result.markdown.contains("Duplicate lower-score copy"))
    }
}
