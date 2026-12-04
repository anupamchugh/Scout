//
//  AddLinkIntent.swift
//  Scout
//
//  "Add this link to Scout" from the share sheet (through Shortcuts), Shortcuts or Siri: the link becomes a saved
//  story in Scout. It reads the page's title on device and contacts no one.
//

import AppIntents
import Foundation
import LinkPresentation
import ScoutKit

struct AddLinkIntent: AppIntent {
    static let title = LocalizedStringResource("Add Link to Scout", comment: "Shortcuts and Siri action name: save a web link as a story in Scout.")
    static let description = IntentDescription(LocalizedStringResource("Save a link as a story in Scout. Works from the share sheet through Shortcuts.", comment: "Shortcuts description of the Add Link to Scout action."))
    static var supportedModes: IntentModes { .background }

    @Parameter(title: LocalizedStringResource("Link", comment: "Shortcuts parameter of Add Link to Scout: the web address to save."),
               inputConnectionBehavior: .connectToPreviousIntentResult)
    var url: URL

    init() {}
    init(url: URL) { self.url = url }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<StoryEntity> {
        guard url.scheme == "https" || url.scheme == "http" else {
            throw $url.needsValueError(IntentDialog(LocalizedStringResource("Which web link should Scout save?", comment: "Siri asks again when Add Link to Scout got something that isn't a web link.")))
        }
        let context = ScoutStore.container.mainContext
        let saved = try SavedLinks.save(url, title: await Self.title(of: url), in: context)
        Task { await SpotlightIndex.reindex(in: context) }
        let entity = ScoutEntities.story(saved.pick)
        let dialog = saved.isNew
            ? IntentDialog(LocalizedStringResource("Saved “\(saved.pick.title)” to Scout.", comment: "Siri reply after Add Link to Scout saved a new story. %@ is the story title."))
            : IntentDialog(LocalizedStringResource("“\(saved.pick.title)” is already in Scout.", comment: "Siri reply when the link was already saved. %@ is the story title."))
        return .result(value: entity, dialog: dialog)
    }

    /// The page title from its metadata, on device; nil when it can't be read in ten seconds.
    @MainActor
    static func title(of url: URL) async -> String? {
        let provider = LPMetadataProvider()
        provider.timeout = 10
        return try? await provider.startFetchingMetadata(for: url).title
    }
}
