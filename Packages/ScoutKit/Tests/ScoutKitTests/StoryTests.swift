import Foundation
import Testing
@testable import ScoutKit

@Suite("Writer, Story and Source language")
struct StoryTests {
    private let item = FeedItem(guid: "g1", title: "Actors in practice",
                                link: URL(string: "https://medium.com/@ada/actors-in-practice-1a2b?source=rss")!,
                                creator: "Ada Writer", published: Date(timeIntervalSince1970: 1_800_000_000),
                                categories: ["swift", "concurrency"], snippet: "")

    @Test("A feed item becomes a story with its writer, source and the clean link")
    func fromFeedItem() {
        let story = Story(item, from: .tag("swift"))
        #expect(story.writer == Writer(name: "Ada Writer", handle: "ada"))
        #expect(story.writer.id == item.authorKey)
        #expect(story.writer.source == .author("ada"))
        #expect(story.link.absoluteString == "https://medium.com/@ada/actors-in-practice-1a2b")
    }

    @Test("Story JSON round-trips with the schema name, for every kind of source", arguments: [
        Source.tag("swift"), .author("ada"), .publication("better-programming"), .feed(URL(string: "https://news.ycombinator.com/rss")!),
    ])
    func roundTrip(source: Source) throws {
        let story = Story(item, from: source)
        let data = try JSONEncoder().encode(story)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["schema"] as? String == "scout.story.v1")
        #expect(try JSONDecoder().decode(Story.self, from: data) == story)
    }

    @Test("A source encodes as kind and value")
    func sourceShape() throws {
        let data = try JSONEncoder().encode(Source.publication("better-programming"))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: String])
        #expect(object == ["kind": "publication", "value": "better-programming"])
    }

    @Test("A document with another schema is refused")
    func refusesOtherSchema() throws {
        var object = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(Story(item, from: .tag("swift")))) as? [String: Any])
        object["schema"] = "scout.story.v0"
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(Story.self, from: data) }
    }

    @Test("Strands name the source, the writer and each topic, for the story canvas")
    func strands() {
        let story = Story(item, from: .tag("swift"))
        #expect(story.strands == [.from(.tag("swift")), .writtenBy(story.writer), .about(topic: "swift"), .about(topic: "concurrency")])
    }
}
