//
//  IssueEditorView.swift
//  Scout
//

import ScoutKit
import SwiftData
import SwiftUI

struct IssueEditorView: View {
    @Bindable var issue: IssueDraft
    @Environment(\.modelContext) private var context
    @State private var showsPreview = false
    @State private var copied = false
    @State private var agents = IssueAgents()
    @Environment(ScoutModel.self) private var model

    private var content: IssueContent { issue.content }

    /// Empty text clears the line, so "no line" stays nil and the Editor runs as before.
    private var editorLine: Binding<String> {
        Binding(get: { issue.editorLine ?? "" }, set: { issue.editorLine = $0.isEmpty ? nil : $0 })
    }

    /// Entries grouped by the Curator's sections, in order; one group before the agents run.
    private var groups: [(name: String, entries: [IssueEntry])] {
        var order: [String] = []
        var byName: [String: [IssueEntry]] = [:]
        for entry in issue.orderedEntries {
            if byName[entry.section] == nil { order.append(entry.section) }
            byName[entry.section, default: []].append(entry)
        }
        return order.map { ($0, byName[$0]!) }
    }

    var body: some View {
        List {
            Section {
                agentPanel
            } header: { MonoLabel(LocalizedStringResource("Agents · on device", comment: "Issue editor: section header above the on-device agents that draft the newsletter issue.")) }

            Section {
                TextField(LocalizedStringResource("Issue title", comment: "Issue editor: placeholder of the newsletter issue's title field."), text: $issue.title).font(.title3.weight(.semibold))
                Stepper(LocalizedStringResource("Issue \(issue.number)", comment: "Issue editor stepper label. %lld is the newsletter issue number."), value: $issue.number, in: 1...999)
            } header: { MonoLabel(LocalizedStringResource("Issue · Editor's title", comment: "Issue editor: section header above the title, which the Editor agent can write.")) }

            Section {
                TextField(LocalizedStringResource("Editor's line, e.g. This week: agents that ship", comment: "Issue editor: placeholder of the optional angle the Editor agent follows, with an example after e.g."), text: editorLine)
                    .accessibilityIdentifier("issue.editorLine")
            } header: { MonoLabel(LocalizedStringResource("Angle · Editor's line", comment: "Issue editor: section header above the optional angle for the Editor agent.")) } footer: {
                Text("Optional. The Editor agent follows its angle for the title and intro; facts still come from your stories.", comment: "Issue editor: footer explaining the optional angle field.")
            }

            Section {
                if let streaming = agents.streamingIntro {
                    // The Editor's intro as it is written; the Checker decides what is saved.
                    Text(streaming).foregroundStyle(Color.inkSecondary).frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    TextField(LocalizedStringResource("A short intro for readers", comment: "Issue editor: placeholder of the newsletter issue's intro field."), text: $issue.intro, axis: .vertical).lineLimit(2...8)
                }
                if ModelAvailability.current.isAvailable && !issue.intro.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(["Shorter", "More technical", "Plainer"], id: \.self) { chip in
                            Button(chip) { Task { await agents.followUp(chip, issue: issue, in: context) } }
                                .buttonStyle(.bordered).controlSize(.small)
                                .disabled(agents.isRunning)
                        }
                    }
                }
            } header: { MonoLabel(LocalizedStringResource("Intro · Editor", comment: "Issue editor: section header above the intro, which the Editor agent can write.")) }

            if !issue.agentFlags.isEmpty {
                Section {
                    ForEach(issue.agentFlags, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.footnote) }
                        .foregroundStyle(.orange)
                } header: { MonoLabel(LocalizedStringResource("Checker", comment: "Issue editor: section header above what code rejected or replaced in the draft.")) }
            }

            ForEach(groups, id: \.name) { group in
                Section {
                    ForEach(group.entries) { IssueEntryRow(entry: $0) }
                        .onMove { move($0, $1, in: group.entries) }
                        .onDelete { delete($0, in: group.entries) }
                } header: {
                    if group.name.isEmpty { MonoLabel(LocalizedStringResource("Entries · drag to reorder", comment: "Issue editor: section header above the issue's entries when they are not grouped.")) } else { MonoLabel(group.name) }
                } footer: {
                    if issue.entries.isEmpty { Text("Swipe a writer or story up in Today to add it here.", comment: "Issue editor: shown when the issue has no entries yet.") }
                }
            }

            if let name = issue.spotlightName, !issue.spotlightQuestions.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(issue.spotlightHandle.map { "\(name) · @\($0)" } ?? name).font(.headline)
                        if !issue.spotlightIntro.isEmpty { Text(verbatim: issue.spotlightIntro).font(.callout) }
                        ForEach(issue.spotlightQuestions, id: \.self) { Text(verbatim: "• \($0)").font(.callout).foregroundStyle(Color.inkSecondary) }
                    }
                    .padding(.vertical, 4)
                } header: { MonoLabel(LocalizedStringResource("Writer spotlight · Spotlight agent", comment: "Issue editor: section header above the featured writer chosen by the Spotlight agent.")) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.paper)
        .navigationTitle(issue.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            #if os(iOS)
            ToolbarItem { EditButton() }
            #endif
            ToolbarItem {
                Menu(LocalizedStringResource("Export", comment: "Issue editor toolbar menu for copying or sharing the issue."), systemImage: "square.and.arrow.up") {
                    Button(copied ? LocalizedStringResource("Copied", comment: "Issue editor Export menu item title after the issue was copied.") : LocalizedStringResource("Copy Markdown", comment: "Issue editor Export menu item that copies the issue as Markdown."), systemImage: "doc.on.doc") {
                        Pasteboard.copy(IssueRenderer.markdown(content))
                        copied = true
                    }
                    ShareLink(LocalizedStringResource("Share Markdown / HTML", comment: "Issue editor Export menu item that shares the issue as Markdown and HTML files."), item: IssueExport(issue: content),
                              preview: SharePreview(content.heading))
                    ShareLink(LocalizedStringResource("Share llms.txt", comment: "Issue editor Export menu item that shares the issue as an llms.txt file. llms.txt is a file name, not translated."), item: IssueLLMsExport(issue: content), preview: SharePreview(LocalizedStringResource("llms.txt", comment: "File name in the share sheet preview for the llms.txt export. Not translated.")))
                }
            }
            ToolbarItem {
                Button(LocalizedStringResource("Preview", comment: "Issue editor toolbar button that shows the rendered issue."), systemImage: "eye") { showsPreview = true }
                    .accessibilityIdentifier("issue.preview")
            }
        }
        .sheet(isPresented: $showsPreview) { IssuePreview(content: content) }
        .task(id: issue.entries.count) {
            for entry in issue.orderedEntries { await LinkPreview.fetch(into: entry) }
            try? context.save()
        }
    }

    @ViewBuilder
    private var agentPanel: some View {
        if case .unavailable(let reason) = ModelAvailability.current {
            Label(reason, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(Color.inkSecondary)
        } else {
            Button(agents.isRunning ? LocalizedStringResource("Drafting…", comment: "Issue editor button title while the agents are drafting.") : LocalizedStringResource("Draft with agents", comment: "Issue editor button: on-device agents draft sections, blurbs, spotlight, title and intro."), systemImage: "sparkles") {
                Task { await agents.run(issue, in: context, pack: model.activePack) }
            }
            .buttonStyle(.glassProminent)
            .disabled(agents.isRunning || issue.entries.isEmpty)
            .accessibilityIdentifier("issue.agents")
            if agents.isRunning || !agents.finished.isEmpty {
                ForEach(IssueAgents.Step.allCases, id: \.self) { step in
                    HStack {
                        if agents.finished.contains(step) {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.scoutGreen)
                        } else if agents.current == step {
                            ProgressView()
                        } else {
                            Image(systemName: "circle").foregroundStyle(Color.hairline)
                        }
                        Text(step.title).font(.footnote)
                    }
                }
            }
            if let message = agents.message { Text(message).font(.footnote).foregroundStyle(Color.inkSecondary) }
            Text("Curator picks sections from your stories, Blurber writes a line each, Spotlight features a shortlisted writer, Editor titles it. Code checks every link, title and author and replaces anything that fails.", comment: "Issue editor: explains what each agent does and that code checks the result.")
                .font(.caption).foregroundStyle(Color.inkSecondary)
        }
    }

    private func move(_ source: IndexSet, _ destination: Int, in group: [IssueEntry]) {
        var reordered = group
        reordered.move(fromOffsets: source, toOffset: destination)
        let positions = group.map(\.position).sorted()
        for (entry, position) in zip(reordered, positions) { entry.position = position }
        try? context.save()
    }

    private func delete(_ offsets: IndexSet, in group: [IssueEntry]) {
        for index in offsets { context.delete(group[index]) }
        try? context.save()
    }
}

struct IssueEntryRow: View {
    @Bindable var entry: IssueEntry
    @Environment(\.modelContext) private var context
    @State private var isDrafting = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if let data = entry.previewImage, let image = PlatformImage(data: data) {
                    Image(platformImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "doc.richtext").foregroundStyle(Color.inkSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.paper)
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(.rect(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 6) {
                Text(entry.previewTitle ?? entry.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                Text(entry.handle.map { "\(entry.authorName) · @\($0)" } ?? entry.authorName)
                    .font(.caption).foregroundStyle(Color.inkSecondary)
                HStack {
                    TextField(LocalizedStringResource("One-line note", comment: "Issue editor entry row: placeholder of the one-line note about this story."), text: $entry.note, axis: .vertical).font(.callout).lineLimit(1...3)
                    if ModelAvailability.current.isAvailable && entry.note.isEmpty {
                        Button(LocalizedStringResource("Draft note", comment: "Issue editor entry row button: Apple Intelligence drafts the one-line note."), systemImage: "sparkles") { Task { await draft() } }
                            .labelStyle(.iconOnly)
                            .disabled(isDrafting)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .safeAreaInset(edge: .bottom, spacing: 6) {
            if let flag = entry.flag {
                Label(flag, systemImage: "exclamationmark.triangle")
                    .font(.caption2).foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(entry.flag == nil ? 0 : 8)
        .overlay {
            if entry.flag != nil { RoundedRectangle(cornerRadius: 12).strokeBorder(.orange, lineWidth: 1.5) }
        }
    }

    private func draft() async {
        isDrafting = true
        defer { isDrafting = false }
        let guid = entry.postGuid
        let snippet = (try? context.fetch(FetchDescriptor<StoredPost>(predicate: #Predicate { $0.guid == guid })).first?.snippet) ?? ""
        if let note = try? await CopyWriter.entryNote(title: entry.title, snippet: snippet) { entry.note = note }
    }
}

struct IssuePreview: View {
    let content: IssueContent
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(content.heading).font(.title2.bold())
                    if !content.intro.isEmpty { Text(content.intro) }
                    ForEach(Array(content.entries.enumerated()), id: \.offset) { _, entry in
                        Text(rendered(entry)).tint(.scoutBlue)
                    }
                    Divider()
                    MonoLabel(LocalizedStringResource("Markdown", comment: "Issue preview: label above the issue's Markdown source. Technical name, usually not translated."))
                    Text(IssueRenderer.markdown(content))
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.card, in: .rect(cornerRadius: 12))
                }
                .padding()
            }
            .background(Color.paper)
            .navigationTitle(LocalizedStringResource("Preview", comment: "Navigation title of the issue preview sheet."))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { Button(LocalizedStringResource("Done", comment: "Toolbar button that closes the issue preview sheet.")) { dismiss() }.accessibilityIdentifier("preview.done") }
        }
    }

    /// One Markdown bullet, parsed so its link is tappable.
    private func rendered(_ entry: IssueContent.Entry) -> AttributedString {
        let single = IssueContent(number: content.number, title: content.title, intro: "", entries: [entry])
        let line = IssueRenderer.markdown(single).split(separator: "\n").last.map(String.init) ?? entry.title
        return (try? AttributedString(markdown: "•" + line.dropFirst())) ?? AttributedString(entry.title)
    }
}
