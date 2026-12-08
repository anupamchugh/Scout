//
//  ScoutComposerBar.swift
//  Scout
//
//  WearOver-style Obsidian Liquid Glass composer bar with `+` attachment menu,
//  inline 32x32 pinned story chip, floating `@` mention popover, and Send trigger.
//

import ScoutKit
import SwiftData
import SwiftUI

struct ScoutComposerBar: View {
    @Environment(ScoutModel.self) private var model
    @Environment(\.openURL) private var openURL

    @State private var promptText = ""
    @State private var attachedStory: ScoutAttachedStory?
    @State private var showsMentionPopover = false
    @State private var mentionQuery = ""
    @State private var agent = ScoutWearoverAgent()
    @State private var activeResult: ScoutWearoverResult?
    @State private var showsURLPrompt = false
    @State private var manualURLInput = ""
    @FocusState private var isInputFocused: Bool

    private static let obsidianTint = Color(red: 0.08, green: 0.09, blue: 0.11)

    private var canSend: Bool {
        !agent.isRunning && (!promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attachedStory != nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsMentionPopover {
                ScoutMentionPopover(
                    query: mentionQuery,
                    onSelect: insertMention(_:),
                    onDismiss: {
                        withAnimation(.snappy(duration: 0.2)) {
                            showsMentionPopover = false
                            mentionQuery = ""
                        }
                    }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            VStack(alignment: .leading, spacing: 8) {
                if let story = attachedStory {
                    attachedStoryChip(story)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                HStack(alignment: .bottom, spacing: 8) {
                    attachmentMenuButton

                    TextField(
                        "Ask @hn, @medium, @compare, @blueprint…",
                        text: $promptText,
                        prompt: Text("Ask @hn, @medium, @compare, @blueprint…")
                            .foregroundStyle(Color.white.opacity(0.48)),
                        axis: .vertical
                    )
                    .font(.subheadline)
                    .foregroundStyle(Color.white)
                    .tint(Color.scoutGreen)
                    .lineLimit(1...3)
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit { triggerSend() }
                    .onChange(of: promptText) { _, newValue in
                        updateMentionTrigger(for: newValue)
                    }
                    .padding(.vertical, 7)
                    .accessibilityIdentifier("scout.composer.input")

                    mentionToggleButton
                    sendButton
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Self.obsidianTint.opacity(0.86))
            )
            .glassEffect(
                .regular.tint(Self.obsidianTint.opacity(0.62)),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(0.24), radius: 14, y: 6)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .padding(.top, 4)
        .animation(.snappy(duration: 0.22), value: showsMentionPopover)
        .animation(.snappy(duration: 0.22), value: attachedStory)
        .sheet(item: $activeResult) { result in
            ScoutConsensusBlueprintSheet(result: result)
        }
        .alert("Paste Story URL", isPresented: $showsURLPrompt) {
            TextField("https://news.ycombinator.com/item?id=…", text: $manualURLInput)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .autocorrectionDisabled()
            Button("Pin Story") {
                let cleaned = manualURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty {
                    attachedStory = ScoutAttachedStory.fromURLString(cleaned)
                }
                manualURLInput = ""
            }
            Button("Cancel", role: .cancel) {
                manualURLInput = ""
            }
        } message: {
            Text("Pin an HN or Medium link to compare perspectives and draft a SwiftUI blueprint.")
        }
        .accessibilityIdentifier("scout.composerBar")
    }

    // MARK: - Subviews

    private var attachmentMenuButton: some View {
        Menu {
            Button {
                attachedStory = .sampleHNMedium
            } label: {
                Label("Attach Sample HN+Medium Story", systemImage: "sparkles.rectangle.stack")
            }

            if let liveDeckStory = currentDeckStory() {
                Button {
                    attachedStory = liveDeckStory
                } label: {
                    Label("Pin Top Deck Story", systemImage: "pin")
                }
            }

            Button {
                pasteStoryURL()
            } label: {
                Label("Paste Story URL", systemImage: "link.badge.plus")
            }

            if attachedStory != nil {
                Divider()
                Button(role: .destructive) {
                    attachedStory = nil
                } label: {
                    Label("Clear Attachment", systemImage: "xmark.circle")
                }
            }
        } label: {
            Image(systemName: "plus")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.white)
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(0.12), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Attach story")
        .accessibilityIdentifier("scout.composer.plus")
    }

    private func attachedStoryChip(_ story: ScoutAttachedStory) -> some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [story.tintColor.opacity(0.32), story.tintColor.opacity(0.14)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: story.symbolName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(story.tintColor)
            }
            .frame(width: 32, height: 32)
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(story.tintColor.opacity(0.35), lineWidth: 0.6)
            )

            VStack(alignment: .leading, spacing: 1) {
                Text(story.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                Text(story.sourceLabel)
                    .font(.caption2.monospaced())
                    .foregroundStyle(Color.white.opacity(0.6))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                attachedStory = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.white.opacity(0.75))
                    .frame(width: 22, height: 22)
                    .background(Color.white.opacity(0.12), in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Clear attached story")
            .accessibilityIdentifier("scout.composer.clearChip")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.6)
        )
        .accessibilityIdentifier("scout.composer.attachedChip")
    }

    private var mentionToggleButton: some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) {
                if showsMentionPopover {
                    showsMentionPopover = false
                    mentionQuery = ""
                } else {
                    mentionQuery = ""
                    showsMentionPopover = true
                }
            }
        } label: {
            Text("@")
                .font(.subheadline.monospaced().weight(.bold))
                .foregroundStyle(showsMentionPopover ? Color.black : Color.white)
                .frame(width: 32, height: 32)
                .background(
                    showsMentionPopover ? Color.scoutGreen : Color.white.opacity(0.12),
                    in: .circle
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Toggle @ mentions")
        .accessibilityIdentifier("scout.composer.mentionToggle")
    }

    private var sendButton: some View {
        Button {
            triggerSend()
        } label: {
            Group {
                if agent.isRunning {
                    ProgressView()
                        .controlSize(.small)
                        .tint(Color.white)
                } else {
                    Image(systemName: "arrow.up")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(canSend ? Color.black : Color.white.opacity(0.4))
                }
            }
            .frame(width: 32, height: 32)
            .background(
                canSend ? Color.scoutGreen : Color.white.opacity(0.10),
                in: .circle
            )
        }
        .buttonStyle(.plain)
        .disabled(!canSend)
        .accessibilityLabel("Send prompt")
        .accessibilityIdentifier("scout.composer.send")
    }

    // MARK: - Actions

    private func updateMentionTrigger(for text: String) {
        guard let lastAt = text.lastIndex(of: "@") else {
            if showsMentionPopover && !mentionQuery.isEmpty {
                showsMentionPopover = false
                mentionQuery = ""
            }
            return
        }

        let isValidBoundary: Bool = {
            if lastAt == text.startIndex { return true }
            let before = text[text.index(before: lastAt)]
            return before.isWhitespace || before.isNewline
        }()

        guard isValidBoundary else { return }

        let afterAt = text[text.index(after: lastAt)...]
        if afterAt.contains(where: { $0.isWhitespace || $0.isNewline }) {
            showsMentionPopover = false
            mentionQuery = ""
        } else {
            mentionQuery = String(afterAt)
            showsMentionPopover = true
        }
    }

    private func insertMention(_ mention: ScoutMention) {
        if let lastAt = promptText.lastIndex(of: "@") {
            let afterAt = promptText[promptText.index(after: lastAt)...]
            if !afterAt.contains(where: { $0.isWhitespace || $0.isNewline }) {
                promptText.replaceSubrange(lastAt..<promptText.endIndex, with: "\(mention.token) ")
            } else {
                appendToken(mention.token)
            }
        } else {
            appendToken(mention.token)
        }

        showsMentionPopover = false
        mentionQuery = ""
        isInputFocused = true
    }

    private func appendToken(_ token: String) {
        if promptText.isEmpty || promptText.hasSuffix(" ") {
            promptText += "\(token) "
        } else {
            promptText += " \(token) "
        }
    }

    private func pasteStoryURL() {
        if let raw = Pasteboard.read()?.trimmingCharacters(in: .whitespacesAndNewlines),
           let url = URL(string: raw),
           let scheme = url.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            attachedStory = ScoutAttachedStory.fromURLString(raw)
        } else {
            manualURLInput = Pasteboard.read() ?? ""
            showsURLPrompt = true
        }
    }

    private func currentDeckStory() -> ScoutAttachedStory? {
        if let topStory = model.storyDeck.first {
            let isHN = topStory.post.authorKey.hasPrefix("hn:")
            return ScoutAttachedStory(
                id: topStory.id,
                title: topStory.post.title,
                sourceLabel: isHN ? "Hacker News" : "Medium",
                urlString: topStory.post.link,
                symbolName: isHN ? "flame.fill" : "doc.richtext.fill",
                tintHex: isHN ? 0xFF7A2F : 0x4FB283,
                summary: topStory.post.snippet
            )
        }
        if let topWriter = model.deck.first {
            let isHN = topWriter.authorKey.hasPrefix("hn:")
            return ScoutAttachedStory(
                id: topWriter.bestPost.guid,
                title: topWriter.bestPost.title,
                sourceLabel: isHN ? "HN · \(topWriter.name)" : "Medium · \(topWriter.name)",
                urlString: topWriter.bestPost.link,
                symbolName: isHN ? "flame.fill" : "doc.richtext.fill",
                tintHex: isHN ? 0xFF7A2F : 0x4FB283,
                summary: topWriter.bestPost.snippet
            )
        }
        return nil
    }

    private func triggerSend() {
        guard canSend else { return }
        let submittedText = promptText
        let story = attachedStory
        let mentions = ScoutMention.extractMentions(from: submittedText)

        showsMentionPopover = false
        mentionQuery = ""
        isInputFocused = false

        Task {
            let result = await agent.run(
                prompt: submittedText,
                attachedStory: story,
                mentions: mentions,
                container: model.container
            )
            activeResult = result
        }
    }
}
