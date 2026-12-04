//
//  SpotlightIndex.swift
//  Scout
//

import CoreSpotlight
import AppIntents
import Foundation
import ScoutKit
import SwiftData
import UniformTypeIdentifiers

/// Shortlisted writers and their posts go into Core Spotlight; `CSUserQuery` searches them semantically.
enum SpotlightIndex {
    static let domain = "scout-shortlist"

    /// Shortlisted writers with their stored posts, and saved stories, from the store.
    @MainActor
    static func reindex(in context: ModelContext) async {
        let decisions = (try? context.fetch(FetchDescriptor<Decision>())) ?? []
        let keys = decisions.filter { $0.verdict != .pass }.map(\.authorKey)
        let posts = (try? context.fetch(FetchDescriptor<StoredPost>(predicate: #Predicate { keys.contains($0.authorKey) }))) ?? []
        let pass = Verdict.pass.rawValue
        let picks = (try? context.fetch(FetchDescriptor<StoryPick>(predicate: #Predicate { $0.verdictRaw != pass }))) ?? []
        await index(decisions, posts: posts, picks: picks)
    }

    /// Each item keeps its `author:`/`post:` identifier for Scout's own search and carries its App Intents entity
    /// (`WriterEntity`, `StoryEntity`), so Spotlight, Siri and Shortcuts can act on it.
    @MainActor
    static func index(_ decisions: [Decision], posts: [StoredPost], picks: [StoryPick] = []) async {
        let byAuthor = Dictionary(grouping: posts, by: \.authorKey)
        var items: [String: CSSearchableItem] = [:]
        for decision in decisions where decision.verdict != .pass {
            let entity = ScoutEntities.writer(decision)
            let writer = CSSearchableItem(uniqueIdentifier: "author:\(decision.authorKey)", domainIdentifier: domain, attributeSet: entity.attributeSet)
            await writer.associateAppEntity(entity)
            items[writer.uniqueIdentifier] = writer
            for post in byAuthor[decision.authorKey] ?? [] {
                let attributes = CSSearchableItemAttributeSet(contentType: .text)
                attributes.title = post.title
                attributes.contentDescription = "\(post.authorName): \(post.snippet)"
                attributes.keywords = post.categories
                attributes.url = URL(string: post.link)
                items["post:\(post.guid)"] = CSSearchableItem(uniqueIdentifier: "post:\(post.guid)", domainIdentifier: domain, attributeSet: attributes)
            }
        }
        for pick in picks where pick.verdict != .pass {
            let entity = ScoutEntities.story(pick)
            let item = CSSearchableItem(uniqueIdentifier: "post:\(pick.guid)", domainIdentifier: domain, attributeSet: entity.attributeSet)
            await item.associateAppEntity(entity)
            items[item.uniqueIdentifier] = item
        }
        try? await CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [domain])
        try? await CSSearchableIndex.default().indexSearchableItems(Array(items.values))
    }

    /// Identifiers (`author:<key>` or `post:<guid>`) Spotlight's semantic search returns for `text`.
    static func search(_ text: String) async -> [String] {
        let context = CSUserQueryContext()
        context.fetchAttributes = ["title", "contentDescription"]
        let query = CSUserQuery(userQueryString: text, userQueryContext: context)
        var identifiers: [String] = []
        do {
            for try await element in query.responses {
                if case .item(let item) = element { identifiers.append(item.item.uniqueIdentifier) }
                if identifiers.count >= 20 { break }
            }
        } catch {
            return identifiers
        }
        return identifiers
    }
}
