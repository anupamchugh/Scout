import Foundation
import Testing
@testable import ScoutKit

@Test func storyContextDistinguishesMissingMetricsFromZero() throws {
    let story = StoryContext(storyID: "example", title: "Example", sourceURL: "https://example.com/story", claps: 0,
                             readingMinutes: nil, textAvailability: "Title only")
    let data = Data(try story.promptJSON().utf8)
    let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(object["claps"] as? Int == 0)
    #expect(object["readingMinutes"] is NSNull)
    #expect(object["wordCount"] is NSNull)
    #expect(object["metadataSource"] is NSNull)
}
