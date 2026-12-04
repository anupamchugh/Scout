//
//  HNSearchTests.swift
//  ScoutKitTests
//

import Foundation
import Testing
@testable import ScoutKit

struct HNSearchTests {

    static let json = """
        {"hits":[
          {"objectID":"50749376","title":"Prelude 9B open European model","url":"https://openeurollm.eu/blog/prelude-announcement",
           "author":"magru","points":891,"num_comments":229,"created_at_i":1796319171,"_tags":["story","front_page"]},
          {"objectID":"50750001","title":"Ask HN: How do you read feeds?","url":null,"author":"someone","points":12,
           "num_comments":4,"created_at_i":1796320000,"story_text":"<p>Curious what <i>people</i> use.</p>","_tags":["story","ask_hn"]},
          {"objectID":"50750002","title":null,"url":null,"author":"x","created_at_i":1796320000}
        ]}
        """

    @Test func queriesUseThePublicSearchAPI() {
        #expect(HNSearch.Query.frontPage.url.absoluteString == "https://hn.algolia.com/api/v1/search?tags=front_page&hitsPerPage=30")
        #expect(HNSearch.Query.showHN.url.absoluteString == "https://hn.algolia.com/api/v1/search_by_date?tags=show_hn&hitsPerPage=30")
        #expect(HNSearch.Query.keyword("swift actors").url.absoluteString
                == "https://hn.algolia.com/api/v1/search_by_date?query=swift%20actors&tags=story&hitsPerPage=30")
    }

    @Test func hitsBecomeFeedItemsKeyedByTheHNItem() throws {
        let items = try HNSearch.parse(Data(Self.json.utf8))
        #expect(items.count == 2, "a hit without a title is dropped")
        let story = items[0]
        #expect(story.guid == "https://news.ycombinator.com/item?id=50749376")
        #expect(story.link.absoluteString == "https://openeurollm.eu/blog/prelude-announcement")
        #expect(story.published == Date(timeIntervalSince1970: 1_796_319_171))
        #expect(story.creator.isEmpty, "the writer is filled in from the HN item, as for the RSS feed")
        let ask = items[1]
        #expect(ask.link.absoluteString == "https://news.ycombinator.com/item?id=50750001")
        #expect(ask.snippet == "Curious what people use.")
        #expect(HackerNewsLink.itemID(from: ask.guid) == 50_750_001)
    }

    @Test func hackerNewsRSSFeedsAreReadThroughTheSearchAPI() {
        #expect(HNSearch.Query(feed: URL(string: "https://news.ycombinator.com/rss")!) == .frontPage)
        #expect(HNSearch.Query(feed: URL(string: "https://news.ycombinator.com/showrss")!) == .showHN)
        #expect(HNSearch.Query(feed: URL(string: "https://hn.algolia.com/api/v1/search_by_date?query=swift&tags=story")!) == .keyword("swift"))
        #expect(HNSearch.Query(feed: URL(string: "https://example.com/rss")!) == nil)
    }
}

struct CanonicalURLTests {

    @Test func trackingIsStrippedAndRealQueriesKept() {
        func canonical(_ s: String) -> String { CanonicalURL.canonical(URL(string: s)!).absoluteString }
        #expect(canonical("https://medium.com/@a/post-1a2b3c?source=rss----tag_swift") == "https://medium.com/@a/post-1a2b3c")
        #expect(canonical("https://WWW.Example.com/blog/post/?utm_source=hn&utm_medium=x&ref=top#comments") == "https://example.com/blog/post")
        #expect(canonical("https://news.ycombinator.com/item?id=1") == "https://news.ycombinator.com/item?id=1")
        #expect(canonical("https://news.ycombinator.com/item?id=2") != canonical("https://news.ycombinator.com/item?id=1"))
        #expect(canonical("https://www.youtube.com/watch?v=abc&feature=share") == "https://youtube.com/watch?v=abc")
        #expect(canonical("http://example.com/") == "http://example.com/", "the scheme and a root path stay")
    }

    @Test func feedItemCanonicalLinkUsesIt() {
        let item = FeedItem(guid: "g", title: "t", link: URL(string: "https://news.ycombinator.com/item?id=7")!, creator: "",
                            published: .now, categories: [], snippet: "")
        #expect(item.canonicalLink.absoluteString == "https://news.ycombinator.com/item?id=7")
    }
}

struct RobotsTests {

    static let medium = """
        User-Agent: *
        Disallow: /m/
        Disallow: /@me$
        Disallow: /*/*source=
        Allow: /_/api/users/*/meta

        User-Agent: GPTBot
        Disallow: /
        """

    @Test func starGroupRulesApply() {
        let robots = Robots(Self.medium)
        #expect(robots.allows("/feed/tag/swift"))
        #expect(robots.allows("/feed/@writer"))
        #expect(!robots.allows("/m/signin"))
        #expect(!robots.allows("/@me"))
        #expect(robots.allows("/@meadow"), "$ anchors the end")
        #expect(!robots.allows("/@a/post?source=rss"))
        #expect(robots.crawlDelay == nil)
    }

    @Test func longestMatchWinsAndCrawlDelayIsRead() {
        let robots = Robots("""
            User-agent: *
            Crawl-delay: 30
            Disallow: /private
            Allow: /private/feed
            """)
        #expect(!robots.allows("/private/x"))
        #expect(robots.allows("/private/feed.xml"))
        #expect(robots.crawlDelay == 30)
    }

    @Test func emptyOrMissingAllowsEverything() {
        #expect(Robots("").allows("/anything"))
    }
}
