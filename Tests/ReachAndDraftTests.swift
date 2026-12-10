//
//  ReachAndDraftTests.swift
//  ScoutTests
//
//  "Add this link to Scout", the Spotlight entities, and draft conversations that remember their draft.
//

import Foundation
import FoundationModels
import ScoutKit
import SwiftData
import Testing
@testable import Scout

@MainActor
struct SavedLinkTests {

    @Test func aSharedLinkBecomesASavedStoryOnce() throws {
        let container = ScoutStore.make(inMemory: true)  // a context does not keep its container alive
        let context = container.mainContext
        let first = try SavedLinks.save(URL(string: "https://www.example.com/post/?utm_source=share#top")!,
                                        title: "A post", in: context)
        #expect(first.isNew)
        #expect(first.pick.link == "https://example.com/post")
        #expect(first.pick.title == "A post")
        #expect(first.pick.verdict == .shortlist)
        let again = try SavedLinks.save(URL(string: "https://example.com/post")!, title: nil, in: context)
        #expect(!again.isNew)
        #expect(try context.fetchCount(FetchDescriptor<StoryPick>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<StoredPost>()) == 1)
    }

    @Test func aLinkScoutAlreadyStoredKeepsItsWriter() throws {
        let container = ScoutStore.make(inMemory: true)  // a context does not keep its container alive
        let context = container.mainContext
        var report = FeedClient.Report()
        report.items[.tag("swift")] = [FeedItem(guid: "https://medium.com/p/abc", title: "Actors in practice",
                                                link: URL(string: "https://medium.com/@w/actors-abc?source=rss")!,
                                                creator: "Writer", published: .now, categories: ["swift"], snippet: "")]
        try Ingest.upsert(report, into: context)
        let saved = try SavedLinks.save(URL(string: "https://medium.com/@w/actors-abc")!, title: "ignored", in: context)
        #expect(saved.pick.title == "Actors in practice")
        #expect(saved.pick.authorKey == "w")
        #expect(saved.pick.tags == ["swift"])
    }

    @Test func entitiesComeFromShortlistAndSavedStories() async throws {
        let container = ScoutStore.make(inMemory: true)
        let context = container.mainContext
        context.insert(Decision(authorKey: "w", authorName: "Writer", handle: "w", lane: "Swift", verdict: .shortlist, score: 70,
                                bestPostGuid: "g", bestPostTitle: "Actors", bestPostLink: "https://medium.com/@w/actors"))
        context.insert(Decision(authorKey: "p", authorName: "Passed", handle: nil, lane: "Swift", verdict: .pass, score: 10,
                                bestPostGuid: "h", bestPostTitle: "x", bestPostLink: "https://example.com"))
        _ = try SavedLinks.save(URL(string: "https://example.com/a")!, title: "Saved", in: context)
        try context.save()

        let writers = ScoutEntities.writers(in: context)
        #expect(writers.map(\.id) == ["w"])
        #expect(writers[0].attributeSet.title == "Writer")
        let stories = ScoutEntities.stories(in: context)
        #expect(stories.map(\.title) == ["Saved"])
        #expect(stories[0].attributeSet.contentURL == nil)
        #expect(stories[0].attributeSet.url?.absoluteString == "https://example.com/a")
    }
}

extension CopyWriterStateTests {
@MainActor
struct DraftConversationTests {

    /// "Shorter" is the next turn of the same session, so the request carries the first draft.
    @Test func aRevisionSeesTheDraftItRevises() async throws {
        CopyWriter.container = nil
        let script = ModelScript { index, _ in
            .write(index == 0 ? [#"{"note": "#, #""You wrote \"Actors in practice\". Would you write for Swift?""#, "}"]
                              : [#"{"note": "Would you write for Swift?"}"#])
        }
        CopyWriter.languageModel = ScriptedLanguageModel(script)
        defer { CopyWriter.languageModel = nil }
        let chat = DraftConversation(LanguageModelSession(model: CopyWriter.languageModel!, instructions: CopyWriter.instructions))

        var partials: [String] = []
        _ = try await CopyWriter.streamOutreach(CopyWriter.outreachPrompt(title: "Actors in practice", snippet: "Actors keep state safe.", lane: "Swift"),
                                            in: chat, title: "Actors in practice", snippet: "Actors keep state safe.", lane: "Swift",
                                            partial: { partials.append($0) })
        #expect(partials.count >= 1)
        _ = try await CopyWriter.streamOutreach(CopyWriter.revisionPrompt("Shorter"), in: chat, title: "Actors in practice",
                                            snippet: "Actors keep state safe.", lane: "Swift")

        #expect(script.requests.count == 2)
        let second = script.requests[1].prompts
        #expect(second.count == 2, "the revision request carries the first prompt too")
        #expect(second.last?.hasPrefix("Shorter") == true)
        #expect(script.requests[1].transcript.contains { if case .response = $0 { true } else { false } },
                "and the first draft the model wrote")
    }
}
}
