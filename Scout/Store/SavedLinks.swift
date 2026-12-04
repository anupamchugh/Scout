//
//  SavedLinks.swift
//  Scout
//
//  A link shared to Scout (share sheet, Shortcuts, Siri) becomes a saved story, once per canonical address.
//

import Foundation
import ScoutKit
import SwiftData

@MainActor
enum SavedLinks {
    static let lane = "Shared links"

    /// Saves `url` as a shortlisted story. A post Scout already stored keeps its title, writer and tags; any other
    /// link is filed under its site. Saving the same address again (with tracking or `www.` or not) changes nothing.
    static func save(_ url: URL, title: String?, in context: ModelContext, now: Date = .now) throws -> (pick: StoryPick, isNew: Bool) {
        let link = CanonicalURL.canonical(url).absoluteString
        let post = try context.fetch(FetchDescriptor<StoredPost>(predicate: #Predicate { $0.link == link })).first
            ?? insertPost(link: link, title: title, now: now, in: context)
        let guid = post.guid
        if let existing = try context.fetch(FetchDescriptor<StoryPick>(predicate: #Predicate { $0.guid == guid })).first {
            return (existing, false)
        }
        let pick = StoryPick(guid: post.guid, title: post.title, link: post.link, authorKey: post.authorKey,
                             authorName: post.authorName, handle: post.handle, tags: post.categories, lane: lane,
                             verdict: .shortlist, score: 0, decided: now)
        context.insert(pick)
        try context.save()
        return (pick, true)
    }

    private static func insertPost(link: String, title: String?, now: Date, in context: ModelContext) -> StoredPost {
        let site = URL(string: link)?.host() ?? link
        let cleanTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let post = StoredPost(guid: link, title: cleanTitle?.isEmpty == false ? cleanTitle! : link, link: link,
                              authorName: site, authorKey: "name:\(site)", handle: nil, snippet: "", categories: [],
                              foundUnder: [], published: now, firstSeen: now)
        post.hnID = HackerNewsLink.itemID(from: link)
        context.insert(post)
        return post
    }
}
