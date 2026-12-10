//
//  ShortlistView.swift
//  Scout
//

import ScoutKit
import SwiftData
import SwiftUI

struct ShortlistView: View {
    @Environment(ScoutModel.self) private var model
    @Query(sort: \Decision.decided, order: .reverse) private var decisions: [Decision]
    @Query(sort: \IssueDraft.created, order: .reverse) private var issues: [IssueDraft]
    @Query(filter: #Predicate<StoryPick> { $0.verdictRaw == "shortlist" }, sort: \StoryPick.decided, order: .reverse)
    private var stories: [StoryPick]

    @State private var showsIssue = false

    private var shortlisted: [Decision] { decisions.filter { $0.verdict == .shortlist } }

    private var rows: [ShortlistRow] {
        shortlisted.map { ShortlistRow(name: $0.authorName, handle: $0.handle, lane: $0.lane,
                                       postTitle: $0.bestPostTitle, postURL: $0.bestPostLink, note: $0.note) }
            + stories.map { ShortlistRow(name: $0.authorName, handle: $0.handle, lane: "\($0.lane) · stories",
                                         postTitle: $0.title, postURL: $0.link, note: "") }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(Dictionary(grouping: shortlisted, by: \.lane).sorted(by: { $0.key < $1.key }), id: \.key) { lane, group in
                    Section { ForEach(group) { ShortlistRowView(decision: $0) } } header: { MonoLabel(lane) }
                }
                if !stories.isEmpty {
                    Section {
                        ForEach(stories) { StoryPickRow(pick: $0) }
                    } header: { MonoLabel(LocalizedStringResource("Stories", comment: "Shortlist screen: section header above the stories you kept.")) }
                }
                if let issue = issues.first {
                    Section {
                        NavigationLink {
                            IssueEditorView(issue: issue)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(issue.title).font(.headline).foregroundStyle(Color.ink)
                                Text(issue.entries.count == 1 ? LocalizedStringResource("1 post", comment: "Shortlist screen, next issue row: the issue holds one post.") : LocalizedStringResource("\(issue.entries.count) posts", comment: "Shortlist screen, next issue row. %lld is how many posts the issue holds (never 1)."))
                                    .font(.subheadline).foregroundStyle(Color.inkSecondary)
                            }
                        }
                        .accessibilityIdentifier("shortlist.issue")
                    } header: {
                        MonoLabel(LocalizedStringResource("\(issue.title) · next issue", comment: "Shortlist screen: section header for the next newsletter issue. %@ is the issue's title."))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .overlay {
                if shortlisted.isEmpty && stories.isEmpty && (issues.first?.entries.isEmpty ?? true) {
                    ContentUnavailableView(LocalizedStringResource("Nobody shortlisted yet", comment: "Shortlist screen empty state title."), systemImage: "checkmark.circle",
                                           description: Text("Swipe right on a writer in Today.", comment: "Shortlist screen empty state description: how to shortlist someone."))
                }
            }
            .navigationTitle(LocalizedStringResource("Shortlist", comment: "Navigation title of the Shortlist screen."))
            .navigationDestination(isPresented: $showsIssue) {
                if let issue = issues.first { IssueEditorView(issue: issue) }
            }
            .toolbar {
                if !issues.isEmpty {
                    ToolbarItem {
                        Button(LocalizedStringResource("Issue", comment: "Shortlist toolbar button that opens the next newsletter issue editor."), systemImage: "newspaper") { showsIssue = true }
                            .accessibilityIdentifier("shortlist.openIssue")
                    }
                }
                ToolbarItem {
                    Menu(LocalizedStringResource("Export", comment: "Shortlist toolbar menu for exporting the shortlist as a file."), systemImage: "square.and.arrow.up") {
                        ShareLink(LocalizedStringResource("Markdown", comment: "Shortlist Export menu item: share the shortlist as a Markdown file. Technical name, usually not translated."), item: ShortlistMarkdownExport(rows: rows),
                                  preview: SharePreview(LocalizedStringResource("Shortlist.md", comment: "File name shown in the share sheet preview for the Markdown shortlist export. Not translated.")))
                        ShareLink(LocalizedStringResource("CSV", comment: "Shortlist Export menu item: share the shortlist as a CSV spreadsheet file. Technical name, not translated."), item: ShortlistCSVExport(rows: rows), preview: SharePreview(LocalizedStringResource("Shortlist.csv", comment: "File name shown in the share sheet preview for the CSV shortlist export. Not translated.")))
                    }
                    .disabled(rows.isEmpty)
                }
            }
        }
    }
}

struct ShortlistRowView: View {
    @Bindable var decision: Decision
    @Environment(ScoutModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var isDrafting = false
    @State private var copied = false
    /// The note while it streams in; nil when nothing is being written.
    @State private var streaming: String?

    static let revisions = ["Shorter", "More specific", "Friendlier"]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(decision.authorName).font(.headline).foregroundStyle(Color.ink)
                if let handle = decision.handle {
                    Text("@\(handle)", comment: "A writer's Medium handle after an @ sign. %@ is the handle. Not translated.").font(.subheadline).foregroundStyle(Color.inkSecondary)
                }
                Spacer()
                Text("\(decision.score)", comment: "Shortlist row: the writer's match score. Usually left as is.").font(.subheadline.monospacedDigit()).foregroundStyle(Color.scoutGreen)
            }
            Text(decision.bestPostTitle).font(.subheadline).foregroundStyle(Color.inkSecondary).lineLimit(2)

            ZStack(alignment: .topLeading) {
                if let streaming {
                    // The note as the model writes it; code checks it before it replaces the saved note.
                    Text(streaming)
                        .font(.callout)
                        .foregroundStyle(Color.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Color.paper, in: .rect(cornerRadius: 12))
                        .contentTransition(.opacity)
                } else {
                    TextField(LocalizedStringResource("Outreach note", comment: "Shortlist row: placeholder of the editable outreach note to this writer."), text: $decision.note, axis: .vertical)
                        .font(.callout)
                        .lineLimit(2...10)
                        .padding(10)
                        .background(Color.paper, in: .rect(cornerRadius: 12))
                }
                if isDrafting { ProgressView().padding(10).frame(maxWidth: .infinity, alignment: .trailing) }
            }

            if ModelAvailability.current.isAvailable && !decision.note.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(Self.revisions, id: \.self) { chip in
                        Button(chip) { Task { await draft(revising: chip) } }
                            .buttonStyle(.bordered).controlSize(.small).font(.caption)
                            .disabled(isDrafting)
                    }
                }
            }

            HStack(spacing: 10) {
                Button(copied ? LocalizedStringResource("Copied", comment: "Shortlist row button title after the outreach note was copied.") : LocalizedStringResource("Copy note", comment: "Shortlist row button that copies the outreach note."), systemImage: copied ? "checkmark" : "doc.on.doc") {
                    Pasteboard.copy(decision.note + "\n\n" + decision.bestPostLink)
                    copied = true
                }
                .disabled(decision.note.isEmpty)
                Button(LocalizedStringResource("Open post", comment: "Shortlist row button that opens the writer's best post in the browser."), systemImage: "safari") {
                    if let url = URL(string: decision.bestPostLink) { openURL(url) }
                }
                Spacer()
                Button(LocalizedStringResource("Draft", comment: "Shortlist row button: Apple Intelligence drafts an outreach note on device."), systemImage: "sparkles") { Task { await draft() } }
                    .labelStyle(.iconOnly)
                    .disabled(isDrafting)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .font(.caption)
            .lineLimit(1)
        }
        .padding(.vertical, 6)
        .swipeActions {
            Button(LocalizedStringResource("Remove", comment: "Shortlist row swipe action that takes the writer off the shortlist."), systemImage: "arrow.uturn.backward", role: .destructive) { model.undo(decision) }
        }
        .task(id: decision.authorKey) { if decision.note.isEmpty { await draft() } }
    }

    private func draft(revising instruction: String? = nil) async {
        isDrafting = true
        defer {
            isDrafting = false
            streaming = nil
        }
        if let note = await model.draftNote(for: decision, revising: instruction, partial: { streaming = $0 }) {
            decision.note = note
            copied = false
        }
    }
}

struct StoryPickRow: View {
    let pick: StoryPick
    @Environment(ScoutModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Query private var writerDecisions: [Decision]

    init(pick: StoryPick) {
        self.pick = pick
        let key = pick.authorKey
        _writerDecisions = Query(filter: #Predicate<Decision> { $0.authorKey == key })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(pick.title).font(.headline).foregroundStyle(Color.ink).lineLimit(3)
            Text(pick.handle.map { "\(pick.authorName) · @\($0)" } ?? pick.authorName)
                .font(.subheadline).foregroundStyle(Color.inkSecondary)
            FlowLayout { ForEach(pick.tags, id: \.self) { TagChip(text: $0) } }
            // Wraps instead of truncating: three buttons don't fit one line on an iPhone.
            FlowLayout(spacing: 10) {
                Button(LocalizedStringResource("Open post", comment: "Shortlisted story row button that opens the post in the browser."), systemImage: "safari") { if let url = URL(string: pick.link) { openURL(url) } }
                Button(writerDecisions.isEmpty ? LocalizedStringResource("Shortlist writer", comment: "Shortlisted story row button that also shortlists the story's writer.") : LocalizedStringResource("Writer shortlisted", comment: "Shortlisted story row button title once the story's writer is on the shortlist."),
                       systemImage: writerDecisions.isEmpty ? "person.badge.plus" : "checkmark") { model.shortlistWriter(of: pick) }
                    .disabled(!writerDecisions.isEmpty)
                if let story = ScoutEntities.story(pick).story {
                    ShareLink(item: story, preview: SharePreview(pick.title)) {
                        Label(LocalizedStringResource("Share story", comment: "Shortlisted story row button: shares the story with its writer, source and topics, or its title to apps that don't read Scout stories."), systemImage: "square.and.arrow.up")
                    }
                }
            }
            // In a FlowLayout the automatic label style drops the titles and leaves icon-only pills.
            .labelStyle(.titleAndIcon)
            .buttonStyle(.bordered)
            .controlSize(.small)
            .font(.caption)
            .lineLimit(1)
        }
        .padding(.vertical, 6)
        .swipeActions {
            Button(LocalizedStringResource("Remove", comment: "Shortlisted story row swipe action that takes the story off the shortlist."), systemImage: "arrow.uturn.backward", role: .destructive) { model.undoStory(pick) }
        }
    }
}
