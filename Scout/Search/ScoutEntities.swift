//
//  ScoutEntities.swift
//  Scout
//
//  Shortlisted writers and saved stories as App Intents entities, indexed in Spotlight, so Spotlight, Siri and
//  Shortcuts can find and pass them around. Read from the store; nothing here ranks or writes.
//

import AppIntents
import CoreSpotlight
import Foundation
import SwiftData

struct WriterEntity: IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: LocalizedStringResource("Shortlisted Writer", comment: "Spotlight and Shortcuts: the type name of a writer on the Scout shortlist."))
    static let defaultQuery = WriterQuery()

    let id: String
    let name: String
    let handle: String?
    let lane: String
    let bestPostTitle: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(lane): \(bestPostTitle)")
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet(contentType: .contact)
        attributes.title = name
        attributes.contentDescription = "\(lane): \(bestPostTitle)"
        attributes.keywords = [lane] + (handle.map { [$0] } ?? [])
        return attributes
    }
}

struct StoryEntity: IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: LocalizedStringResource("Saved Story", comment: "Spotlight and Shortcuts: the type name of a story saved in Scout."))
    static let defaultQuery = StoryQuery()

    let id: String
    let title: String
    let author: String
    let link: URL?
    let tags: [String]

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(author)")
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet(contentType: .text)
        attributes.title = title
        attributes.contentDescription = author
        attributes.keywords = tags
        attributes.url = link
        return attributes
    }
}

@MainActor
enum ScoutEntities {
    static func writers(in context: ModelContext) -> [WriterEntity] {
        let pass = Verdict.pass.rawValue
        let decisions = (try? context.fetch(FetchDescriptor<Decision>(predicate: #Predicate { $0.verdictRaw != pass },
                                                                       sortBy: [SortDescriptor(\.decided, order: .reverse)]))) ?? []
        return decisions.map(writer)
    }

    static func writer(_ decision: Decision) -> WriterEntity {
        WriterEntity(id: decision.authorKey, name: decision.authorName, handle: decision.handle, lane: decision.lane,
                     bestPostTitle: decision.bestPostTitle)
    }

    static func stories(in context: ModelContext) -> [StoryEntity] {
        let pass = Verdict.pass.rawValue
        let picks = (try? context.fetch(FetchDescriptor<StoryPick>(predicate: #Predicate { $0.verdictRaw != pass },
                                                                    sortBy: [SortDescriptor(\.decided, order: .reverse)]))) ?? []
        return picks.map(story)
    }

    static func story(_ pick: StoryPick) -> StoryEntity {
        StoryEntity(id: pick.guid, title: pick.title, author: pick.authorName, link: URL(string: pick.link), tags: pick.tags)
    }
}

struct WriterQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [WriterEntity.ID]) async throws -> [WriterEntity] {
        ScoutEntities.writers(in: ScoutStore.container.mainContext).filter { identifiers.contains($0.id) }
    }

    @MainActor
    func suggestedEntities() async throws -> [WriterEntity] {
        Array(ScoutEntities.writers(in: ScoutStore.container.mainContext).prefix(20))
    }
}

struct StoryQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [StoryEntity.ID]) async throws -> [StoryEntity] {
        ScoutEntities.stories(in: ScoutStore.container.mainContext).filter { identifiers.contains($0.id) }
    }

    @MainActor
    func suggestedEntities() async throws -> [StoryEntity] {
        Array(ScoutEntities.stories(in: ScoutStore.container.mainContext).prefix(20))
    }
}
