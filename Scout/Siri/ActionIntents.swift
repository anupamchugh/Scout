//
//  ActionIntents.swift
//  Scout
//
//  Each suggested action is also an App Intent, so Shortcuts and Siri run the same code a tap does.
//

import AppIntents
import Foundation
import ScoutKit
import SwiftData

struct ShortlistWriterIntent: AppIntent {
    static let title: LocalizedStringResource = LocalizedStringResource("Shortlist a Writer", comment: "Shortcuts and Siri action name: shortlist a stored writer by handle.")
    static let description = IntentDescription(LocalizedStringResource("Add a writer Scout has stored to your shortlist.", comment: "Shortcuts description of the Shortlist a Writer action."))
    static var supportedModes: IntentModes { .background }

    @Parameter(title: LocalizedStringResource("Writer handle", comment: "Shortcuts parameter of Shortlist a Writer: the writer's Medium handle.")) var handle: String

    init() {}
    init(handle: String) { self.handle = handle }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let key = handle.trimmingCharacters(in: CharacterSet(charactersIn: "@ "))
        let context = ScoutStore.container.mainContext
        guard let post = try context.fetch(FetchDescriptor<StoredPost>(predicate: #Predicate { $0.authorKey == key },
                                                                      sortBy: [SortDescriptor(\.published, order: .reverse)])).first
        else { return .result(dialog: IntentDialog(LocalizedStringResource("Scout hasn't seen @\(key) yet.", comment: "Siri reply to Shortlist a Writer when no stored post has this author. %@ is the handle without the @."))) }
        guard try context.fetchCount(FetchDescriptor<Decision>(predicate: #Predicate { $0.authorKey == key })) == 0 else {
            return .result(dialog: IntentDialog(LocalizedStringResource("\(post.authorName) is already decided.", comment: "Siri reply to Shortlist a Writer when the writer was already shortlisted or passed. %@ is the writer's name.")))
        }
        context.insert(Decision(authorKey: key, authorName: post.authorName, handle: post.handle, lane: "Shortcuts",
                                verdict: .shortlist, score: 0, bestPostGuid: post.guid, bestPostTitle: post.title, bestPostLink: post.link))
        try context.save()
        return .result(dialog: IntentDialog(LocalizedStringResource("Shortlisted \(post.authorName).", comment: "Siri reply after Shortlist a Writer succeeds. %@ is the writer's name.")))
    }
}

struct MuteTagIntent: AppIntent {
    static let title: LocalizedStringResource = LocalizedStringResource("Mute a Tag", comment: "Shortcuts and Siri action name: rank cards with a tag lower.")
    static let description = IntentDescription(LocalizedStringResource("Rank cards with this tag lower in the active role pack.", comment: "Shortcuts description of the Mute a Tag action."))
    static var supportedModes: IntentModes { .background }

    @Parameter(title: LocalizedStringResource("Tag", comment: "Shortcuts parameter of Mute a Tag: the Medium tag to mute.")) var tag: String

    init() {}
    init(tag: String) { self.tag = tag }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = ScoutStore.container.mainContext
        let record = ScoutStore.taste(for: PackStore.pack(id: PackStore.activeID), in: context)
        var taste = record.taste
        taste.tagWeights[tag.lowercased()] = -1
        record.taste = taste
        try context.save()
        return .result(dialog: IntentDialog(LocalizedStringResource("Muted \(tag).", comment: "Siri reply after Mute a Tag. %@ is the tag name.")))
    }
}

struct FollowWriterIntent: AppIntent {
    static let title: LocalizedStringResource = LocalizedStringResource("Follow a Writer", comment: "Shortcuts and Siri action name: add a Medium writer's own feed as a lane.")
    static let description = IntentDescription(LocalizedStringResource("Add a Medium writer's own feed as a lane.", comment: "Shortcuts description of the Follow a Writer action."))
    static var supportedModes: IntentModes { .background }

    @Parameter(title: LocalizedStringResource("Writer handle", comment: "Shortcuts parameter of Follow a Writer: the writer's Medium handle.")) var handle: String

    init() {}
    init(handle: String) { self.handle = handle }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let key = handle.trimmingCharacters(in: CharacterSet(charactersIn: "@ "))
        let model = ScoutModel(container: ScoutStore.container, usesDemoData: false)
        return model.followWriter(handle: key, name: "@\(key)")
            ? .result(dialog: IntentDialog(LocalizedStringResource("Following @\(key).", comment: "Siri reply after Follow a Writer adds the lane. %@ is the handle without the @."))) : .result(dialog: IntentDialog(LocalizedStringResource("You already follow @\(key).", comment: "Siri reply to Follow a Writer when that writer's lane already exists. %@ is the handle without the @.")))
    }
}
