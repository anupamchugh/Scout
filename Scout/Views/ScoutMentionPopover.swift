//
//  ScoutMentionPopover.swift
//  Scout
//
//  WearOver-style Obsidian Liquid Glass `@` mention popover for Scout local signals
//  and cross-app Alcor suite handoffs.
//

import SwiftUI

enum ScoutMentionGroup: String, CaseIterable, Identifiable, Sendable {
    case scout = "Scout Signals"
    case alcor = "Alcor Suite"

    var id: String { rawValue }
}

struct ScoutMention: Identifiable, Hashable, Sendable {
    let handle: String
    let title: String
    let subtitle: String
    let systemImage: String
    let group: ScoutMentionGroup
    let tintHex: UInt32
    let urlScheme: String?

    var id: String { handle }
    var token: String { "@\(handle)" }

    var tintColor: Color {
        Color(
            red: Double((tintHex >> 16) & 0xFF) / 255.0,
            green: Double((tintHex >> 8) & 0xFF) / 255.0,
            blue: Double(tintHex & 0xFF) / 255.0
        )
    }

    static let all: [ScoutMention] = [
        // Local Scout mentions
        ScoutMention(
            handle: "hn",
            title: "Hacker News",
            subtitle: "Hacker News signal & skeptic thread pulse",
            systemImage: "flame.fill",
            group: .scout,
            tintHex: 0xFF7A2F,
            urlScheme: nil
        ),
        ScoutMention(
            handle: "medium",
            title: "Medium",
            subtitle: "Medium RSS feeds & topic deep dives",
            systemImage: "doc.richtext.fill",
            group: .scout,
            tintHex: 0x4FB283,
            urlScheme: nil
        ),
        ScoutMention(
            handle: "writer",
            title: "Writer",
            subtitle: "Shortlisted writers & voice signal",
            systemImage: "person.crop.circle.badge.checkmark",
            group: .scout,
            tintHex: 0x6E9BE6,
            urlScheme: nil
        ),
        ScoutMention(
            handle: "critique",
            title: "Critique",
            subtitle: "Quote-verified story critique & evidence",
            systemImage: "text.quote",
            group: .scout,
            tintHex: 0xA78BFA,
            urlScheme: nil
        ),
        ScoutMention(
            handle: "compare",
            title: "Compare",
            subtitle: "HN vs. Medium consensus & conflicts",
            systemImage: "arrow.left.arrow.right.circle.fill",
            group: .scout,
            tintHex: 0x2DD4BF,
            urlScheme: nil
        ),
        ScoutMention(
            handle: "issue",
            title: "Issue",
            subtitle: "Draft newsletter issue from pinned picks",
            systemImage: "newspaper.fill",
            group: .scout,
            tintHex: 0xFBBF24,
            urlScheme: nil
        ),
        ScoutMention(
            handle: "blueprint",
            title: "Blueprint",
            subtitle: "DeepDive SwiftUI project blueprint",
            systemImage: "cube.transparent.fill",
            group: .scout,
            tintHex: 0xC084FC,
            urlScheme: nil
        ),

        // Cross-app Alcor mentions
        ScoutMention(
            handle: "docpolish",
            title: "DocPolish",
            subtitle: "Export dossier PDF via docpolish://",
            systemImage: "doc.viewfinder.fill",
            group: .alcor,
            tintHex: 0x38BDF8,
            urlScheme: "docpolish://"
        ),
        ScoutMention(
            handle: "feedloom",
            title: "FeedLoom",
            subtitle: "Pull saved Focus Lane article",
            systemImage: "tray.and.arrow.down.fill",
            group: .alcor,
            tintHex: 0x34D399,
            urlScheme: "feedloom://"
        ),
        ScoutMention(
            handle: "folio",
            title: "Folio",
            subtitle: "Pin visual card to Folio board",
            systemImage: "rectangle.stack.badge.plus",
            group: .alcor,
            tintHex: 0xF472B6,
            urlScheme: "folio://"
        ),
    ]

    static func filtered(by query: String) -> [ScoutMention] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return all }
        return all.filter {
            $0.handle.contains(trimmed)
                || $0.title.lowercased().contains(trimmed)
                || $0.subtitle.lowercased().contains(trimmed)
        }
    }

    static func extractMentions(from text: String) -> [ScoutMention] {
        let lowered = text.lowercased()
        return all.filter { mention in
            lowered.contains(mention.token)
        }
    }
}

/// Floating Obsidian Liquid Glass popover listing local Scout and cross-app Alcor `@` mentions.
struct ScoutMentionPopover: View {
    let query: String
    let onSelect: (ScoutMention) -> Void
    let onDismiss: () -> Void

    private static let obsidianTint = Color(red: 0.08, green: 0.09, blue: 0.11)

    private var matches: [ScoutMention] {
        ScoutMention.filtered(by: query)
    }

    private func groupItems(_ group: ScoutMentionGroup) -> [ScoutMention] {
        matches.filter { $0.group == group }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().overlay(Color.white.opacity(0.10))

            if matches.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Color.white.opacity(0.55))
                    Text("No matching @mention")
                        .font(.footnote)
                        .foregroundStyle(Color.white.opacity(0.65))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(ScoutMentionGroup.allCases) { group in
                            let items = groupItems(group)
                            if !items.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(group.rawValue.uppercased())
                                        .font(.caption2.monospaced().weight(.semibold))
                                        .tracking(0.9)
                                        .foregroundStyle(Color.white.opacity(0.55))
                                        .padding(.horizontal, 10)
                                        .padding(.top, 4)

                                    ForEach(items) { mention in
                                        mentionRow(mention)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 6)
                }
                .frame(maxHeight: 248)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Self.obsidianTint.opacity(0.86))
        )
        .glassEffect(
            .regular.tint(Self.obsidianTint.opacity(0.65)),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75)
        )
        .shadow(color: Color.black.opacity(0.32), radius: 18, y: 8)
        .accessibilityIdentifier("scout.mentionPopover")
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "at")
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.scoutGreen)
            Text(query.isEmpty ? "Mention a Scout signal or Alcor app" : "Matching @\(query)")
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.85))
                .lineLimit(1)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.white.opacity(0.65))
                    .frame(width: 22, height: 22)
                    .background(Color.white.opacity(0.10), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close mentions")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func mentionRow(_ mention: ScoutMention) -> some View {
        Button {
            onSelect(mention)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: mention.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(mention.tintColor)
                    .frame(width: 28, height: 28)
                    .background(mention.tintColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(mention.token)
                            .font(.subheadline.monospaced().weight(.semibold))
                            .foregroundStyle(Color.white)
                        if mention.urlScheme != nil {
                            Text("ALCOR")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(mention.tintColor)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(mention.tintColor.opacity(0.14), in: .capsule)
                        }
                    }
                    Text(mention.subtitle)
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.65))
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.left")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.white.opacity(0.4))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("scout.mention.\(mention.handle)")
    }
}
