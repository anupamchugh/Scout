//
//  NewTopicLaneView.swift
//  Scout
//
//  Type any topic in plain words. Apple Intelligence suggests tag names; Scout checks each one against
//  Medium's public feed, adds tags it already knows that mean something close, and builds a lane from
//  the tags that are real. The model only guesses words; code decides which become the lane.
//

import ScoutKit
import SwiftData
import SwiftUI

struct NewTopicLaneView: View {
    @Environment(ScoutModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var topic = ""
    @State private var name = ""
    @State private var finding = false
    @State private var suggested: Set<String> = []
    @State private var checked: [TopicTags.Checked] = []
    @State private var nearby: [String] = []
    @State private var picked: [String] = []
    @State private var note: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(LocalizedStringResource("Apple tech, blogging, engineering management…", comment: "New topic sheet: placeholder of the topic field, with example topics."), text: $topic)
                        .onSubmit { Task { await find() } }
                        .accessibilityIdentifier("topic.field")
                    Button(finding ? LocalizedStringResource("Checking Medium…", comment: "New topic sheet: button title while Scout checks the suggested tags on Medium.") : LocalizedStringResource("Find tags", comment: "New topic sheet: button that asks Apple Intelligence for tags and checks them on Medium."), systemImage: "sparkle.magnifyingglass") { Task { await find() } }
                        .disabled(topic.trimmingCharacters(in: .whitespaces).isEmpty || finding)
                        .accessibilityIdentifier("topic.find")
                } footer: {
                    Text("Apple Intelligence suggests tag names on this device. Scout reads each tag's Medium feed and keeps only tags that have posts.", comment: "New topic sheet: footer explaining how tags are suggested and checked.")
                }
                if let note { Section { Text(note).font(.footnote).foregroundStyle(Color.inkSecondary) } }

                if !checked.isEmpty {
                    Section {
                        ForEach(checked, id: \.tag) { entry in
                            tagRow(entry.tag, detail: detail(for: entry), enabled: entry.isLive)
                        }
                    } header: { MonoLabel(LocalizedStringResource("Checked on Medium", comment: "New topic sheet: section header above tags whose Medium feeds were checked.")) }
                }
                if !nearby.isEmpty {
                    Section {
                        ForEach(nearby, id: \.self) { tag in
                            tagRow(tag, detail: Text("Already in your catalog, close in meaning", comment: "New topic sheet: detail under a tag Scout already knows that is close in meaning to the topic."), enabled: true)
                        }
                    } header: { MonoLabel(LocalizedStringResource("Tags Scout already knows", comment: "New topic sheet: section header above tags from the catalog that are close to the topic.")) }
                }
                if !checked.isEmpty {
                    Section {
                        TextField(LocalizedStringResource("Lane name", comment: "New topic sheet: text field for the new lane's name."), text: $name).accessibilityIdentifier("topic.name")
                    }
                }
            }
            .navigationTitle(LocalizedStringResource("New topic", comment: "Navigation title of the sheet that makes a lane from a topic in your own words."))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(LocalizedStringResource("Cancel", comment: "Toolbar button that closes the New topic sheet without adding a lane.")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringResource("Add", comment: "New topic sheet: confirm button that adds the lane with the checked tags.")) {
                        let lane = name.trimmingCharacters(in: .whitespaces)
                        model.addLane(name: lane.isEmpty ? topic : lane, tags: picked, theme: topic)
                        dismiss()
                    }
                    .disabled(picked.isEmpty)
                    .accessibilityIdentifier("topic.add")
                }
            }
        }
    }

    private func detail(for entry: TopicTags.Checked) -> Text {
        guard entry.isLive else { return Text("No posts on Medium under this tag", comment: "New topic sheet: detail under a suggested tag whose Medium feed is empty.") }
        let posts = Text("^[\(entry.posts) post](inflect: true) now", comment: "New topic sheet: detail under a tag. %lld is how many posts its Medium feed has now; the word post agrees with the number.")
        return suggested.contains(entry.tag) ? Text("Suggested by Apple Intelligence · \(posts)", comment: "New topic sheet: detail under a tag Apple Intelligence suggested. %@ is the post count text, such as 12 posts now.") : Text("From your words · \(posts)", comment: "New topic sheet: detail under a tag taken from the words of your topic. %@ is the post count text, such as 12 posts now.")
    }

    private func tagRow(_ tag: String, detail: Text, enabled: Bool) -> some View {
        Button {
            if let index = picked.firstIndex(of: tag) { picked.remove(at: index) } else { picked.append(tag) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: tag).foregroundStyle(enabled ? Color.ink : Color.inkSecondary)
                    detail.font(.caption).foregroundStyle(Color.inkSecondary)
                }
                Spacer()
                if picked.contains(tag) { Image(systemName: "checkmark").foregroundStyle(Color.scoutGreen) }
            }
        }
        .disabled(!enabled)
        .accessibilityAddTraits(picked.contains(tag) ? .isSelected : [])
    }

    private func find() async {
        let text = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        finding = true
        defer { finding = false }
        note = nil
        var guesses: [String] = []
        if ModelAvailability.current.isAvailable {
            do { guesses = try await CopyWriter.tagGuesses(for: text) } catch { note = WriterCopy.message(for: error) }
        } else {
            note = String(localized: "Apple Intelligence isn't available, so Scout checked the words of your topic only.", comment: "New topic sheet note when the on-device model is unavailable, so only the topic's own words were checked.")
        }
        let candidates = TopicTags.candidates(topic: text, guesses: guesses)
        suggested = Set(guesses.compactMap(TopicTags.slug))
        checked = await model.checkTags(candidates)
            .sorted { $0.posts != $1.posts ? $0.posts > $1.posts : $0.tag < $1.tag }
        let live = Set(checked.filter(\.isLive).map(\.tag))
        let known = TagCatalogStore.all(context, limit: 600).map(\.tag).filter { !live.contains($0) && !candidates.contains($0) }
        nearby = TopicTags.nearby(text, among: known, limit: 8).map(\.tag)
        picked = TopicTags.laneTags(checked: checked, nearby: [], limit: 6)
        if name.isEmpty { name = text.prefix(1).uppercased() + text.dropFirst() }
        if live.isEmpty { note = String(localized: "None of those tags has posts on Medium. Try other words.", comment: "New topic sheet note when no suggested tag has posts on Medium.") }
    }
}
