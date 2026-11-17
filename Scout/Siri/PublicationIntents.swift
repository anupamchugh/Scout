//
//  PublicationIntents.swift
//  Scout
//
//  Ask Siri about programming publications. "Check programming publications in Scout" scans the latest feeds
//  in code (titles, writers, stock phrases; seconds, no model). "Check Level Up Coding for slop in Scout" reads
//  one publication on device with the StoryCritique rubric and reports good and bad slop. Siri speaks text
//  that code writes from computed numbers (PublicationBriefing); the model never writes the numbers.
//

import AppIntents
import Foundation
import ScoutKit

enum ProgrammingPublication: String, AppEnum, CaseIterable {
    case levelUpCoding = "gitconnected"
    case betterProgramming = "better-programming"
    case itnext = "itnext"
    case javaScriptInPlainEnglish = "javascript-in-plain-english"
    case stackademic = "stackademic"
    case dataScienceCollective = "data-science-collective"

    static let typeDisplayRepresentation: TypeDisplayRepresentation = TypeDisplayRepresentation(name: LocalizedStringResource("Publication", comment: "Shortcuts type name for a Medium programming publication."))
    static let caseDisplayRepresentations: [ProgrammingPublication: DisplayRepresentation] = [
        .levelUpCoding: DisplayRepresentation(title: LocalizedStringResource("Level Up Coding", comment: "Name of a Medium programming publication in Shortcuts. Proper name, not translated.")),
        .betterProgramming: DisplayRepresentation(title: LocalizedStringResource("Better Programming", comment: "Name of a Medium programming publication in Shortcuts. Proper name, not translated.")),
        .itnext: DisplayRepresentation(title: LocalizedStringResource("ITNEXT", comment: "Name of a Medium programming publication in Shortcuts. Proper name, not translated.")),
        .javaScriptInPlainEnglish: DisplayRepresentation(title: LocalizedStringResource("JavaScript in Plain English", comment: "Name of a Medium programming publication in Shortcuts. Proper name, not translated.")),
        .stackademic: DisplayRepresentation(title: LocalizedStringResource("Stackademic", comment: "Name of a Medium programming publication in Shortcuts. Proper name, not translated.")),
        .dataScienceCollective: DisplayRepresentation(title: LocalizedStringResource("Data Science Collective", comment: "Name of a Medium programming publication in Shortcuts. Proper name, not translated.")),
    ]

    var choice: PublicationChoice {
        PublicationChoice.presets.first { $0.key == rawValue } ?? PublicationChoice(name: rawValue, key: rawValue)
    }
}

struct CheckPublicationsIntent: AppIntent {
    static let title: LocalizedStringResource = LocalizedStringResource("Check Programming Publications", comment: "Shortcuts and Siri action name: scan six programming publications on Medium for formulaic writing.")
    static let description = IntentDescription(
        LocalizedStringResource("Scan the latest posts of Level Up Coding, Better Programming, ITNEXT, JavaScript in Plain English, Stackademic and Data Science Collective for formula titles, one-writer queues and stock phrases.", comment: "Shortcuts description of Check Programming Publications. The publication names are Medium publication titles, not translated."))
    static var supportedModes: IntentModes { .background }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let text = await Self.briefing()
        return .result(dialog: IntentDialog(full: LocalizedStringResource("\(text)", comment: "Siri dialog after Check Programming Publications. The placeholder is the briefing text the app composed."), supporting: LocalizedStringResource("Latest programming publications.", comment: "Short Siri dialog shown beside the publications briefing.")))
    }

    /// Feeds in parallel; a feed that fails is named rather than dropped silently.
    static func briefing() async -> String {
        let choices = ProgrammingPublication.allCases.map(\.choice)
        var sides: [String: PublicationSide] = [:]
        var failed: [String] = []
        await withTaskGroup(of: (String, PublicationSide?).self) { group in
            for choice in choices {
                group.addTask { (choice.key, try? await PublicationBriefing.quickSide(choice)) }
            }
            for await (key, side) in group {
                if let side { sides[key] = side } else { failed.append(choices.first { $0.key == key }?.name ?? key) }
            }
        }
        var text = PublicationBriefing.overview(choices.compactMap { sides[$0.key] })
        if !failed.isEmpty { text += " I couldn’t read \(failed.joined(separator: ", ")) right now." }
        return text
    }
}

struct CheckPublicationSlopIntent: AppIntent {
    static let title: LocalizedStringResource = LocalizedStringResource("Check a Publication for Slop", comment: "Shortcuts and Siri action name: judge one publication's latest posts. Slop means low-quality, formulaic writing.")
    static let description = IntentDescription(
        LocalizedStringResource("Read a publication's latest posts on device with Apple Intelligence and report solid writing, good slop and bad slop.", comment: "Shortcuts description of Check a Publication for Slop. Slop means low-quality, formulaic writing."))
    static var supportedModes: IntentModes { .background }

    @Parameter(title: LocalizedStringResource("Publication", comment: "Shortcuts parameter of Check a Publication for Slop: which Medium publication to read."), default: .levelUpCoding)
    var publication: ProgrammingPublication

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let text = try await Self.report(publication)
        return .result(dialog: IntentDialog(full: LocalizedStringResource("\(text)", comment: "Siri dialog after Check a Publication for Slop. The placeholder is the report text the app composed."), supporting: LocalizedStringResource("\(publication.choice.name), read on this device.", comment: "Short Siri dialog beside the slop report. %@ is the publication's name.")))
    }

    static func report(_ publication: ProgrammingPublication) async throws -> String {
        PublicationBriefing.slopReport(try await PublicationComparison.side(publication.choice))
    }
}

/// Siri's system search ("search Scout for…", and requests Siri reads as a search, such as "check programming
/// publications in Scout"). Publication questions open Compare and run it; anything else opens Search.
@AppIntent(schema: .system.searchInApp)
struct SearchScoutIntent {
    var criteria: StringSearchCriteria

    @MainActor
    func perform() async throws -> some IntentResult {
        Navigator.shared.open(SearchRoute.route(criteria.term))
        return .result()
    }
}
