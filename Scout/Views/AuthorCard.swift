//
//  AuthorCard.swift
//  Scout
//

import ScoutKit
import SwiftUI

/// An opaque card (no glass on content), laid out like the approved deck mockup.
struct AuthorCard: View {
    let candidate: AuthorCandidate
    /// Shown only when the on-device model wrote a line that passed `TextGuard`; otherwise the box is left out.
    let why: String?
    /// From the writer's own feed, computed in code.
    var stats: AuthorStats?
    /// Opens the Ask sheet; nil hides the sparkles button.
    var onAsk: (() -> Void)?
    /// Opens the reader on the best post.
    var onRead: (() -> Void)?
    /// The site's own description from llms.txt, when found.
    var site: SiteContext?

    private var post: PostRecord { candidate.bestPost }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Avatar(name: candidate.name, url: candidate.avatarURL, size: 64)
                Spacer(minLength: 0)
                if let onAsk { AskButton(action: onAsk) }
                VStack(spacing: 0) {
                    Text("\(candidate.score)", comment: "Writer card: the writer's match score. Usually left as is.").font(.title3.monospacedDigit().weight(.semibold)).foregroundStyle(Color.scoutGreen)
                    MonoLabel(LocalizedStringResource("match", comment: "Writer card: small label under the match score."))
                }
                .accessibilityElement(children: .combine)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(candidate.name).font(.title2.weight(.bold)).foregroundStyle(Color.ink).lineLimit(2)
                if let handle = candidate.handle {
                    Text("@\(handle)", comment: "Writer card: the writer's Medium handle after an @ sign. %@ is the handle. Not translated.").font(.callout).foregroundStyle(Color.inkSecondary)
                }
            }
            .accessibilityElement(children: .combine)

            if !post.snippet.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    MonoLabel(LocalizedStringResource("From their latest post", comment: "Writer card: label above an excerpt from the writer's latest post."))
                    Text(post.snippet)
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                        .lineLimit(3)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                MonoLabel(LocalizedStringResource("Best this week", comment: "Writer card: label above the writer's best-matching post this week."))
                Text(post.title).font(.headline).foregroundStyle(Color.ink).lineLimit(3)
                    .onTapGesture { onRead?() }
                    .accessibilityAddTraits(onRead == nil ? [] : .isButton)
                    .accessibilityIdentifier("card.title")
                Text(meta).font(.caption).foregroundStyle(Color.inkSecondary)
            }

            if let site { SiteLine(site: site) }

            if let stats {
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 4) {
                    GridRow {
                        MonoLabel(LocalizedStringResource("Posts / week", comment: "Writer card stats: column header for how many posts the writer publishes a week."))
                        MonoLabel(LocalizedStringResource("Typical length", comment: "Writer card stats: column header for the writer's typical post length in words."))
                        MonoLabel(LocalizedStringResource("Title shape", comment: "Writer card stats: column header for how the writer's titles usually start."))
                    }
                    GridRow {
                        Text(stats.postsPerWeek, format: .number.precision(.fractionLength(1)))
                        Text(stats.typicalWords.map { LocalizedStringResource("\($0.formatted()) words", comment: "Writer card stats: typical post length. %@ is the formatted number of words.") } ?? LocalizedStringResource("—", comment: "Writer card stats: shown when the typical post length is unknown. A dash; usually left as is."))
                        Text(stats.leadingPatterns.first?.rawValue ?? "—").lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Color.ink)
                }
                .accessibilityIdentifier("deck.stats")
            }

            FlowLayout {
                ForEach(candidate.topics, id: \.self) { TagChip(text: $0) }
            }

            Spacer(minLength: 0)

            if let why {
                VStack(alignment: .leading, spacing: 6) {
                    MonoLabel(LocalizedStringResource("Why this writer · on-device model", comment: "Writer card: label above the on-device model's line on why this writer fits the lane."), color: .scoutGreen)
                    Text(verbatim: why).font(.callout).foregroundStyle(Color.ink)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.scoutGreen.opacity(0.09), in: .rect(cornerRadius: 16))
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.card, in: .rect(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).strokeBorder(Color.hairline))
        .shadow(color: .black.opacity(0.06), radius: 18, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("deck.card")
    }

    /// Facts from code: reading time (only from full-text feeds), date and posts in the window.
    private var meta: String {
        var parts: [String] = []
        if let minutes = post.readingMinutes { parts.append("\(minutes) min read") }
        parts.append(post.published.formatted(.relative(presentation: .named)))
        let count = candidate.signals.postsInWindow
        parts.append(count == 1 ? "1 post in window" : "\(count) posts in window")
        return parts.joined(separator: " · ")
    }
}
