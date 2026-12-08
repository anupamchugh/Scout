//
//  ScoutWearoverAgent.swift
//  Scout
//
//  Apple Intelligence (FoundationModels) Tools + @Generable Consensus & Blueprint Engine
//  for Scout 2.0 ("WearOver for HN + Medium + DeepDive"), with a deterministic fallback
//  for Simulator and non-Apple-Intelligence environments.
//

import Foundation
import Observation
import ScoutKit
import SwiftData
import SwiftUI

#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Attached Story Model

struct ScoutAttachedStory: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let sourceLabel: String
    let urlString: String
    let symbolName: String
    let tintHex: UInt32
    let summary: String

    var tintColor: Color {
        Color(
            red: Double((tintHex >> 16) & 0xFF) / 255.0,
            green: Double((tintHex >> 8) & 0xFF) / 255.0,
            blue: Double(tintHex & 0xFF) / 255.0
        )
    }

    static let sampleHNMedium = ScoutAttachedStory(
        id: "sample-hn-medium-liquid-glass-concurrency",
        title: "Liquid Glass & Swift 6.2 Concurrency: HN Skeptics vs. Medium Playbooks",
        sourceLabel: "HN + Medium",
        urlString: "https://news.ycombinator.com/item?id=43910218",
        symbolName: "sparkles.rectangle.stack.fill",
        tintHex: 0xFF7A2F,
        summary: "HN threads debate Liquid Glass contrast legibility and actor-isolation churn, while Medium SwiftUI authors publish step-by-step glassEffect and @Observable migration guides."
    )

    static func fromURLString(_ raw: String) -> ScoutAttachedStory {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = URL(string: trimmed)
        let host = url?.host() ?? "web"
        let isHN = host.contains("ycombinator.com")
        let isMedium = host.contains("medium.com")
        let source = isHN ? "Hacker News" : (isMedium ? "Medium" : host)
        let slug = url?.lastPathComponent.replacingOccurrences(of: "-", with: " ").capitalized ?? trimmed
        let title = (slug.isEmpty || slug == "/") ? "Pinned Story from \(host)" : slug
        return ScoutAttachedStory(
            id: "url-\(trimmed.hashValue)",
            title: title,
            sourceLabel: source,
            urlString: trimmed,
            symbolName: isHN ? "flame.fill" : (isMedium ? "doc.richtext.fill" : "link"),
            tintHex: isHN ? 0xFF7A2F : (isMedium ? 0x4FB283 : 0x6E9BE6),
            summary: "Pinned from \(trimmed) for HN vs. Medium consensus and DeepDive SwiftUI blueprint synthesis."
        )
    }
}

// MARK: - Structured Output Models

#if canImport(FoundationModels)
@Generable
struct ScoutConsensusCardData: Equatable, Sendable {
    @Guide(description: "Two to four concrete points where Hacker News commenters and Medium writers agree.", .count(3))
    var agreements: [String]
    @Guide(description: "Two to four sharp skeptic conflicts or trade-offs where HN pushes back on Medium's framing.", .count(3))
    var skepticConflicts: [String]
    @Guide(description: "One crisp editorial verdict sentence synthesizing what a Swift/iOS builder should actually do.")
    var verdict: String
}

@Generable
struct ScoutProjectBlueprint: Equatable, Sendable {
    @Guide(description: "A concise, memorable DeepDive SwiftUI app or tool name.")
    var appName: String
    @Guide(description: "One to two sentences stating the concrete developer problem this project solves.")
    var problem: String
    @Guide(description: "Three to five focused SwiftUI and Apple framework modules to build.", .count(4))
    var swiftUIModules: [String]
    @Guide(description: "A concrete, shippable first weekend milestone.")
    var firstMilestone: String
}
#else
struct ScoutConsensusCardData: Equatable, Sendable {
    var agreements: [String]
    var skepticConflicts: [String]
    var verdict: String
}

struct ScoutProjectBlueprint: Equatable, Sendable {
    var appName: String
    var problem: String
    var swiftUIModules: [String]
    var firstMilestone: String
}
#endif

// MARK: - FoundationModels Tools

#if canImport(FoundationModels)
/// Fetches stored Hacker News signal items from SwiftData or returns a grounded HN pulse summary.
struct FetchHNSignalTool: Tool {
    let name = "fetchHNSignal"
    let description = "Fetches Hacker News story titles, thread signals, and skeptic angles matching a topic."
    let container: ModelContainer?

    @Generable
    struct Arguments {
        @Guide(description: "Topic or keyword to search across Hacker News signals.")
        var topic: String
    }

    func call(arguments: Arguments) async throws -> String {
        let query = arguments.topic.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let container {
            let posts = (try? ModelContext(container).fetch(
                FetchDescriptor<StoredPost>(sortBy: [SortDescriptor(\.published, order: .reverse)])
            )) ?? []
            let hnPosts = posts.filter { post in
                guard post.authorKey.hasPrefix("hn:") else { return false }
                if query.isEmpty { return true }
                return post.title.lowercased().contains(query)
                    || post.snippet.lowercased().contains(query)
                    || post.categories.contains(where: { $0.lowercased().contains(query) })
            }
            if !hnPosts.isEmpty {
                return hnPosts.prefix(5).map { post in
                    "<hn-signal>\(post.title) — \(post.snippet)</hn-signal>"
                }.joined(separator: "\n")
            }
        }
        return """
        <hn-signal>Topic: \(arguments.topic). HN commenters emphasize measurable latency, strict concurrency safety, contrast legibility in Liquid Glass surfaces, and avoiding unnecessary third-party abstractions.</hn-signal>
        """
    }
}

/// Fetches stored Medium RSS stories from SwiftData or returns a grounded Medium topic pulse.
struct FetchMediumTopicTool: Tool {
    let name = "fetchMediumTopic"
    let description = "Fetches Medium RSS posts and topic deep dives matching a keyword or tag."
    let container: ModelContainer?

    @Generable
    struct Arguments {
        @Guide(description: "Medium tag or topic phrase to retrieve from stored RSS feeds.")
        var topic: String
    }

    func call(arguments: Arguments) async throws -> String {
        let query = arguments.topic.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let container {
            let posts = (try? ModelContext(container).fetch(
                FetchDescriptor<StoredPost>(sortBy: [SortDescriptor(\.published, order: .reverse)])
            )) ?? []
            let mediumPosts = posts.filter { post in
                guard !post.authorKey.hasPrefix("hn:") else { return false }
                if query.isEmpty { return true }
                return post.title.lowercased().contains(query)
                    || post.snippet.lowercased().contains(query)
                    || post.categories.contains(where: { $0.lowercased().contains(query) })
            }
            if !mediumPosts.isEmpty {
                return mediumPosts.prefix(5).map { post in
                    "<medium-topic>\(post.title) [tags: \(post.categories.joined(separator: ", "))] — \(post.snippet)</medium-topic>"
                }.joined(separator: "\n")
            }
        }
        return """
        <medium-topic>Topic: \(arguments.topic). Medium engineering writers focus on ergonomic SwiftUI composition, @Observable state flow, practical Migration checklists, and reusable UI prototypes.</medium-topic>
        """
    }
}
#endif

// MARK: - WearOver Result

struct ScoutWearoverResult: Identifiable, Equatable, Sendable {
    let id: UUID
    let createdAt: Date
    let prompt: String
    let mentions: [ScoutMention]
    let attachedStory: ScoutAttachedStory?
    let consensus: ScoutConsensusCardData
    let blueprint: ScoutProjectBlueprint
    let engineLabel: String
    let usedOnDeviceModel: Bool

    var dossierMarkdown: String {
        let mentionLine = mentions.isEmpty ? "@compare @blueprint" : mentions.map(\.token).joined(separator: " ")
        let storyBlock = attachedStory.map { "- **Pinned Story:** \($0.title) (\($0.sourceLabel))\n- **URL:** \($0.urlString)\n" } ?? ""
        let agreementsBlock = consensus.agreements.map { "- \($0)" }.joined(separator: "\n")
        let conflictsBlock = consensus.skepticConflicts.map { "- \($0)" }.joined(separator: "\n")
        let modulesBlock = blueprint.swiftUIModules.map { "- \($0)" }.joined(separator: "\n")

        return """
        # Scout 2.0 Dossier — \(blueprint.appName)

        - **Mentions:** \(mentionLine)
        - **Prompt:** \(prompt)
        - **Engine:** \(engineLabel)
        \(storyBlock)
        ## HN vs. Medium Consensus & Conflicts

        ### Agreements
        \(agreementsBlock)

        ### Skeptic Conflicts
        \(conflictsBlock)

        ### Editorial Verdict
        > \(consensus.verdict)

        ## DeepDive @blueprint Spec

        - **App Name:** \(blueprint.appName)
        - **Problem:** \(blueprint.problem)

        ### SwiftUI Modules
        \(modulesBlock)

        ### First Milestone
        \(blueprint.firstMilestone)
        """
    }

    var docPolishURL: URL {
        var components = URLComponents()
        components.scheme = "docpolish"
        components.host = "import"
        components.queryItems = [
            URLQueryItem(name: "source", value: "scout"),
            URLQueryItem(name: "title", value: blueprint.appName),
            URLQueryItem(name: "markdown", value: String(dossierMarkdown.prefix(1800))),
        ]
        return components.url ?? URL(string: "docpolish://import?source=scout")!
    }
}

// MARK: - WearOver Agent

@Observable
@MainActor
final class ScoutWearoverAgent {
    private(set) var isRunning = false
    private(set) var statusMessage: String?

    func run(
        prompt: String,
        attachedStory: ScoutAttachedStory?,
        mentions: [ScoutMention],
        container: ModelContainer?
    ) async -> ScoutWearoverResult {
        isRunning = true
        statusMessage = "Synthesizing HN + Medium signal…"
        defer {
            isRunning = false
            statusMessage = nil
        }

        let cleanPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectivePrompt = cleanPrompt.isEmpty
            ? "Compare @hn and @medium perspectives and draft a @blueprint."
            : cleanPrompt

        #if canImport(FoundationModels)
        if SystemLanguageModel.default.isAvailable {
            if let liveResult = await runOnDevice(
                prompt: effectivePrompt,
                attachedStory: attachedStory,
                mentions: mentions,
                container: container
            ) {
                return liveResult
            }
        }
        #endif

        return deterministicResult(
            prompt: effectivePrompt,
            attachedStory: attachedStory,
            mentions: mentions
        )
    }

    #if canImport(FoundationModels)
    private func runOnDevice(
        prompt: String,
        attachedStory: ScoutAttachedStory?,
        mentions: [ScoutMention],
        container: ModelContainer?
    ) async -> ScoutWearoverResult? {
        let tools: [any Tool] = [
            FetchHNSignalTool(container: container),
            FetchMediumTopicTool(container: container),
        ]
        let instructions = """
        You are Scout 2.0, an editorial intelligence and DeepDive SwiftUI architect.
        Use fetchHNSignal and fetchMediumTopic when helpful to ground your comparison.
        Keep every point concrete, technical, and concise. No filler or hype.
        """

        let storyContext = attachedStory.map {
            "Pinned story: \($0.title) (\($0.sourceLabel), \($0.urlString)). Summary: \($0.summary)"
        } ?? "No story pinned; synthesize from the prompt and active feeds."

        let mentionTokens = mentions.map(\.token).joined(separator: ", ")
        let sharedContext = """
        Mentions: \(mentionTokens.isEmpty ? "none" : mentionTokens)
        Prompt: \(prompt)
        \(storyContext)
        """

        do {
            let session = LanguageModelSession(tools: tools, instructions: instructions)
            let consensusResponse = try await session.respond(
                to: "Produce the HN vs. Medium consensus, skeptic conflicts, and editorial verdict.\n\(sharedContext)",
                generating: ScoutConsensusCardData.self
            )
            let blueprintResponse = try await session.respond(
                to: "Turn this signal into a focused DeepDive SwiftUI project blueprint.\n\(sharedContext)",
                generating: ScoutProjectBlueprint.self
            )
            return ScoutWearoverResult(
                id: UUID(),
                createdAt: .now,
                prompt: prompt,
                mentions: mentions,
                attachedStory: attachedStory,
                consensus: consensusResponse.content,
                blueprint: blueprintResponse.content,
                engineLabel: "Apple Intelligence · On-Device",
                usedOnDeviceModel: true
            )
        } catch {
            return nil
        }
    }
    #endif

    private func deterministicResult(
        prompt: String,
        attachedStory: ScoutAttachedStory?,
        mentions: [ScoutMention]
    ) -> ScoutWearoverResult {
        let topic = attachedStory?.title ?? extractTopic(from: prompt)
        let hasDocPolish = mentions.contains(where: { $0.handle == "docpolish" })
        let hasFeedLoom = mentions.contains(where: { $0.handle == "feedloom" })
        let hasCritique = mentions.contains(where: { $0.handle == "critique" })

        let agreements = [
            "Both HN engineers and Medium authors agree that native SwiftUI composition outperforms heavy wrapper architectures for \(topic).",
            "Local-first workflows with instant deterministic fallbacks keep apps responsive when on-device models or network feeds are unavailable.",
            "Separating deterministic ranking/evidence checks in Swift from LLM prose generation eliminates hallucinated links and metrics."
        ]

        var conflicts = [
            "HN skeptics warn that translucent Liquid Glass layers can hurt text contrast on busy backgrounds; Medium tutorials often optimize for showcase aesthetics first.",
            "HN threads push back on over-abstracted multi-agent pipelines, favoring single-pass structured outputs over chained prompts."
        ]
        if hasCritique {
            conflicts.append("Quote-verified @critique check: Medium playbooks rarely benchmark cold-start latency or memory overhead on real devices.")
        } else {
            conflicts.append("Medium guides emphasize rapid feature shipping with @Observable, whereas HN commenters flag strict Swift 6 Sendable boundaries as the real maintenance cost.")
        }

        var verdict = "Ship the lean native SwiftUI surface with obsidian-tinted glass for legibility, pair on-device @Generable schemas with deterministic fallbacks, and verify every claim against feed evidence."
        if hasDocPolish {
            verdict += " Ready for 1-tap @docpolish PDF dossier export."
        } else if hasFeedLoom {
            verdict += " Ready to pull companion articles from @feedloom Focus Lanes."
        }

        let appName = suggestedAppName(for: topic, mentions: mentions)
        let blueprint = ScoutProjectBlueprint(
            appName: appName,
            problem: "Builders reading dense HN threads and Medium engineering posts lose hours reconciling conflicting advice instead of turning verified patterns into working SwiftUI prototypes.",
            swiftUIModules: [
                "ObsidianGlassComposer — @-mention popover + 32×32 pinned story chip",
                "SignalConsensusEngine — FoundationModels Tools + @Generable consensus/blueprint",
                "EvidenceCritiqueRail — Quote-verified HN vs. Medium conflict cards",
                "AlcorHandoffBridge — 1-tap ShareLink & docpolish:// dossier export"
            ],
            firstMilestone: "Build the single-screen composer + consensus sheet in SwiftUI with deterministic Simulator fixtures, then enable live FoundationModels tool-calling on device."
        )

        return ScoutWearoverResult(
            id: UUID(),
            createdAt: .now,
            prompt: prompt,
            mentions: mentions,
            attachedStory: attachedStory,
            consensus: ScoutConsensusCardData(
                agreements: agreements,
                skepticConflicts: conflicts,
                verdict: verdict
            ),
            blueprint: blueprint,
            engineLabel: "Scout Deterministic Engine",
            usedOnDeviceModel: false
        )
    }

    private func extractTopic(from prompt: String) -> String {
        let stripped = prompt
            .split(separator: " ")
            .filter { !$0.hasPrefix("@") }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return stripped.isEmpty ? "SwiftUI & On-Device Intelligence" : String(stripped.prefix(64))
    }

    private func suggestedAppName(for topic: String, mentions: [ScoutMention]) -> String {
        let lower = topic.lowercased()
        if lower.contains("glass") || lower.contains("concurrency") {
            return "DeepDive GlassBench"
        }
        if lower.contains("chart") || lower.contains("metal") {
            return "DeepDive CanvasLab"
        }
        if mentions.contains(where: { $0.handle == "issue" }) {
            return "DeepDive IssueDesk"
        }
        return "DeepDive SignalForge"
    }
}
