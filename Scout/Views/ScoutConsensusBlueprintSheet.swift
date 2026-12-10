//
//  ScoutConsensusBlueprintSheet.swift
//  Scout
//
//  Obsidian Liquid Glass sheet rendering HN vs. Medium Consensus & Conflicts
//  and the DeepDive @blueprint Spec with 1-tap ShareLink and @docpolish handoff.
//

import SwiftUI

struct ScoutConsensusBlueprintSheet: View {
    let result: ScoutWearoverResult

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var copiedToast = false

    private static let obsidianBg = Color(red: 0.06, green: 0.07, blue: 0.09)
    private static let obsidianSurface = Color(red: 0.11, green: 0.12, blue: 0.15)

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 18) {
                    contextBanner
                    consensusCard
                    blueprintCard
                    handoffFooter
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(
                LinearGradient(
                    colors: [Self.obsidianBg, Color(red: 0.09, green: 0.10, blue: 0.13)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .navigationTitle("Scout 2.0 Dossier")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Color.white)
                }
                ToolbarItem(placement: .primaryAction) {
                    ShareLink(
                        item: result.dossierMarkdown,
                        subject: Text(result.blueprint.appName),
                        message: Text("Scout 2.0 Consensus & DeepDive Blueprint")
                    ) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .foregroundStyle(Color.white)
                    }
                    .accessibilityIdentifier("scout.dossier.share")
                }
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("scout.consensusBlueprintSheet")
    }

    // MARK: - Context Banner

    private var contextBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label(result.engineLabel, systemImage: result.usedOnDeviceModel ? "apple.intelligence" : "cpu.fill")
                    .font(.caption2.monospaced().weight(.semibold))
                    .foregroundStyle(Color.scoutGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.scoutGreen.opacity(0.16), in: .capsule)

                Spacer()

                Text(result.createdAt, style: .time)
                    .font(.caption2.monospaced())
                    .foregroundStyle(Color.white.opacity(0.55))
            }

            if let story = result.attachedStory {
                HStack(spacing: 10) {
                    Image(systemName: story.symbolName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(story.tintColor)
                        .frame(width: 32, height: 32)
                        .background(story.tintColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(story.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white)
                            .lineLimit(2)
                        Text(story.sourceLabel)
                            .font(.caption2.monospaced())
                            .foregroundStyle(Color.white.opacity(0.6))
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if !result.mentions.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(result.mentions) { mention in
                        HStack(spacing: 4) {
                            Image(systemName: mention.systemImage)
                                .font(.caption2)
                            Text(mention.token)
                                .font(.caption2.monospaced().weight(.semibold))
                        }
                        .foregroundStyle(mention.tintColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(mention.tintColor.opacity(0.15), in: .capsule)
                    }
                }
            }
        }
        .padding(16)
        .obsidianGlassCard()
    }

    // MARK: - Consensus & Conflicts Card

    private var consensusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.left.arrow.right.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color(red: 0.18, green: 0.83, blue: 0.75))
                VStack(alignment: .leading, spacing: 1) {
                    Text("HN vs. Medium Consensus & Conflicts")
                        .font(.headline)
                        .foregroundStyle(Color.white)
                    Text("SIGNAL SYNTHESIS")
                        .font(.caption2.monospaced().weight(.semibold))
                        .tracking(0.8)
                        .foregroundStyle(Color.white.opacity(0.55))
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                sectionEyebrow("AGREEMENTS", color: Color.scoutGreen)
                ForEach(result.consensus.agreements, id: \.self) { point in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(Color.scoutGreen)
                            .padding(.top, 3)
                        Text(point)
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.92))
                    }
                }
            }

            Divider().overlay(Color.white.opacity(0.10))

            VStack(alignment: .leading, spacing: 8) {
                sectionEyebrow("SKEPTIC CONFLICTS", color: Color.orange)
                ForEach(result.consensus.skepticConflicts, id: \.self) { conflict in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "bolt.trianglebadge.exclamationmark.fill")
                            .font(.caption)
                            .foregroundStyle(Color.orange)
                            .padding(.top, 3)
                        Text(conflict)
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.90))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                sectionEyebrow("EDITORIAL VERDICT", color: Color(red: 0.43, green: 0.61, blue: 0.90))
                Text(result.consensus.verdict)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.white)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.scoutBlue.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.scoutBlue.opacity(0.32), lineWidth: 0.75)
            )
        }
        .padding(16)
        .obsidianGlassCard()
    }

    // MARK: - DeepDive Blueprint Card

    private var blueprintCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "cube.transparent.fill")
                    .font(.title3)
                    .foregroundStyle(Color(red: 0.75, green: 0.52, blue: 0.99))
                VStack(alignment: .leading, spacing: 1) {
                    Text(result.blueprint.appName)
                        .font(.headline)
                        .foregroundStyle(Color.white)
                    Text("DEEPDIVE @BLUEPRINT SPEC")
                        .font(.caption2.monospaced().weight(.semibold))
                        .tracking(0.8)
                        .foregroundStyle(Color.white.opacity(0.55))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                sectionEyebrow("PROBLEM", color: Color.white.opacity(0.65))
                Text(result.blueprint.problem)
                    .font(.subheadline)
                    .foregroundStyle(Color.white.opacity(0.92))
            }

            VStack(alignment: .leading, spacing: 8) {
                sectionEyebrow("SWIFTUI MODULES", color: Color(red: 0.75, green: 0.52, blue: 0.99))
                ForEach(Array(result.blueprint.swiftUIModules.enumerated()), id: \.offset) { index, module in
                    HStack(alignment: .top, spacing: 10) {
                        Text("0\(index + 1)")
                            .font(.caption2.monospaced().weight(.bold))
                            .foregroundStyle(Color(red: 0.75, green: 0.52, blue: 0.99))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color(red: 0.75, green: 0.52, blue: 0.99).opacity(0.16), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        Text(module)
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.92))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                sectionEyebrow("FIRST MILESTONE", color: Color.scoutGreen)
                Text(result.blueprint.firstMilestone)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.white)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.scoutGreen.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.scoutGreen.opacity(0.32), lineWidth: 0.75)
            )
        }
        .padding(16)
        .obsidianGlassCard()
    }

    // MARK: - Handoff Footer

    private var handoffFooter: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                ShareLink(
                    item: result.dossierMarkdown,
                    subject: Text(result.blueprint.appName),
                    message: Text("Scout 2.0 Consensus & DeepDive Blueprint")
                ) {
                    Label("Share Dossier", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                Button {
                    Pasteboard.copy(result.dossierMarkdown)
                    copiedToast = true
                    openURL(result.docPolishURL)
                } label: {
                    Label("@docpolish PDF", systemImage: "doc.viewfinder.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(red: 0.22, green: 0.74, blue: 0.97), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("scout.dossier.docpolish")
            }

            if copiedToast {
                Text("Copied dossier markdown & launched docpolish://")
                    .font(.caption.monospaced())
                    .foregroundStyle(Color(red: 0.22, green: 0.74, blue: 0.97))
                    .transition(.opacity)
            }
        }
    }

    private func sectionEyebrow(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.caption2.monospaced().weight(.semibold))
            .tracking(0.8)
            .foregroundStyle(color)
    }
}

private extension View {
    func obsidianGlassCard() -> some View {
        let tint = Color(red: 0.11, green: 0.12, blue: 0.15)
        return self
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(tint.opacity(0.82))
            )
            .glassEffect(
                .regular.tint(tint.opacity(0.55)),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
            )
    }
}
