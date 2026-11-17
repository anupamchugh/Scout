//
//  StoryCardView.swift
//  Scout
//

import ScoutKit
import SwiftUI

/// One post, in the writer card's style: title large, every tag as a chip, the author line small.
struct StoryCardView: View {
    let story: StoryCandidate
    let laneTags: Set<String>
    let why: String?
    /// Visual packs lead with the post's image, large.
    var imageFirst = false
    /// The writer's avatar from their own feed, when fetched.
    var avatarURL: URL?
    /// Opens the Ask sheet; nil hides the sparkles button.
    var onAsk: (() -> Void)?
    /// The site's own description from llms.txt, when found.
    var site: SiteContext?
    /// Opens the reader on a tap of the title.
    var onRead: (() -> Void)?
    /// Opens a Hacker News thread brief for HN stories.
    var onThreadBrief: ((Int) -> Void)?

    private var post: PostRecord { story.post }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                Avatar(name: post.authorName, url: avatarURL, size: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text(post.authorName).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink).lineLimit(1)
                    if let handle = post.handle {
                        Text("@\(handle)", comment: "Story card: the writer's Medium handle after an @ sign. %@ is the handle. Not translated.").font(.caption).foregroundStyle(Color.inkSecondary).lineLimit(1)
                    }
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                if let onAsk { AskButton(action: onAsk) }
                VStack(spacing: 0) {
                    Text("\(story.score)", comment: "Story card: the story's match score. Usually left as is.").font(.title3.monospacedDigit().weight(.semibold)).foregroundStyle(Color.scoutGreen)
                    MonoLabel(LocalizedStringResource("match", comment: "Story card: small label under the match score."))
                }
                .accessibilityElement(children: .combine)
            }

            if story.lanesSurfacing > 1 { MonoLabel(LocalizedStringResource("Surfaced by \(story.lanesSurfacing) of your lanes", comment: "Story card label. %lld is how many of your lanes found this story (2 or more).")) } else { MonoLabel(LocalizedStringResource("Story", comment: "Story card label when only one lane found this story.")) }

            if imageFirst, let url = post.imageURL.flatMap(URL.init(string:)) {
                // The clear box sets the size; a fill-scaled image overlaid on it can't widen the card.
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 120, maxHeight: 240)
                    .overlay {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Rectangle().fill(Color.paper).overlay(ProgressView())
                        }
                    }
                    .clipShape(.rect(cornerRadius: 18))
                    .layoutPriority(-1)
                    .accessibilityLabel(Text("Image from the post", comment: "VoiceOver label of the image at the top of a story card."))
            }
            Text(post.title).font(imageFirst ? .title3.weight(.bold) : .title2.weight(.bold)).foregroundStyle(Color.ink)
                .lineLimit(imageFirst ? 2 : 4)
                .onTapGesture { onRead?() }
                .accessibilityAddTraits(onRead == nil ? [] : .isButton)
                .accessibilityHint(onRead == nil ? Text(verbatim: "") : Text("Opens the article", comment: "VoiceOver hint on a story card that opens the article in the reader."))
                .accessibilityIdentifier("card.title")
            if !post.snippet.isEmpty {
                Text(post.snippet).font(.body).foregroundStyle(Color.inkSecondary).lineLimit(imageFirst ? 2 : 3)
            }

            if let site { SiteLine(site: site) }

            FlowLayout {
                ForEach(imageFirst ? Array(post.categories.prefix(8)) : post.categories, id: \.self) { tag in
                    TagChip(text: tag)
                        .overlay(Capsule().strokeBorder(laneTags.contains(tag) ? Color.scoutGreen : .clear, lineWidth: 1.5))
                }
            }

            Spacer(minLength: 0)

            if let why {
                VStack(alignment: .leading, spacing: 6) {
                    MonoLabel(LocalizedStringResource("Why this story · on-device model", comment: "Story card: label above the on-device model's line on why this story fits the lane."), color: .scoutGreen)
                    Text(verbatim: why).font(.callout).foregroundStyle(Color.ink)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.scoutGreen.opacity(0.09), in: .rect(cornerRadius: 16))
            }

            if post.isHackerNews {
                HStack {
                    Text(hnFacts).font(.footnote.monospacedDigit()).foregroundStyle(Color.inkSecondary).lineLimit(1)
                    Spacer()
                    if let id = post.hnID, let onThreadBrief {
                        Button(LocalizedStringResource("Thread brief", comment: "Story card button for a Hacker News story: opens an on-device summary of the comment thread."), systemImage: "text.bubble") { onThreadBrief(id) }
                            .buttonStyle(.bordered).controlSize(.small)
                            .accessibilityIdentifier("hn.threadBrief")
                    }
                }
            } else {
                Text(byline).font(.footnote).foregroundStyle(Color.inkSecondary).lineLimit(1)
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

    /// "news.site · ▲ 77 · 5 comments · 2 hours ago", from the HN API and the feed.
    private var hnFacts: String {
        var parts: [String] = []
        if let domain = post.domain, domain != "news.ycombinator.com" { parts.append(domain) }
        if let points = post.hnPoints { parts.append("▲ \(points)") }
        if let comments = post.hnComments { parts.append(comments == 1 ? "1 comment" : "\(comments) comments") }
        parts.append(post.published.formatted(.relative(presentation: .named)))
        return parts.joined(separator: " · ")
    }

    /// Reading time (only from full-text feeds) and date, from the feed.
    private var byline: String {
        var parts: [String] = []
        if let minutes = post.readingMinutes { parts.append("\(minutes) min read") }
        parts.append(post.published.formatted(.relative(presentation: .named)))
        return parts.joined(separator: " · ")
    }
}
