//
//  TagCatalogView.swift
//  Scout
//
//  Every Medium tag Scout has seen on a fetched post, and the "potential tags" that keep turning up
//  beside a lane's own tags. Counts come from code; exploring a tag reads its public RSS feed once.
//

import ScoutKit
import SwiftData
import SwiftUI

/// Potential tags for a set of lane tags, as chips. Tapping a chip calls `onPick`; the arrow explores it.
struct PotentialTagsSection: View {
    @Environment(ScoutModel.self) private var model
    @Environment(\.modelContext) private var context
    let laneTags: Set<String>
    var picked: Set<String> = []
    let onPick: (String) -> Void

    @State private var potential: [TagCatalog.Potential] = []
    @State private var exploring: String?

    var body: some View {
        Section {
            if potential.isEmpty {
                Text("No tags seen beside this lane yet. Refresh Today or explore a tag.", comment: "Potential tags section: shown when no other tags appeared on this lane's posts yet.")
                    .font(.footnote).foregroundStyle(Color.inkSecondary)
            } else {
                FlowLayout(spacing: 6) {
                    ForEach(potential, id: \.tag) { entry in
                        HStack(spacing: 2) {
                            Button { onPick(entry.tag) } label: {
                                FilterCapsuleLabel(title: "\(entry.tag) \(entry.together)", isOn: picked.contains(entry.tag))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("\(entry.tag), seen beside your lane on \(entry.together) posts", comment: "VoiceOver label of a potential tag. The first placeholder is the tag, the second is how many posts carried it beside a lane tag."))
                            Button {
                                Task { await explore(entry.tag) }
                            } label: {
                                Image(systemName: exploring == entry.tag ? "hourglass" : "arrow.down.circle")
                                    .foregroundStyle(Color.scoutBlue)
                            }
                            .buttonStyle(.plain)
                            .disabled(exploring != nil)
                            .accessibilityLabel(Text("Explore \(entry.tag)", comment: "VoiceOver label of the arrow button that reads a potential tag's Medium feed. %@ is the tag."))
                        }
                    }
                }
            }
        } header: {
            MonoLabel(LocalizedStringResource("Potential tags · seen beside your lane tags", comment: "Section header above tags that appeared on posts beside your lane's tags."))
        } footer: {
            Text("The number is how many fetched posts carried that tag beside one of your lane's tags. The arrow reads that tag's feed to find more.", comment: "Potential tags section footer: explains the number beside each tag and the arrow button.")
        }
        .task(id: "\(laneTags.sorted())|\(model.catalogVersion)") {
            potential = TagCatalogStore.potential(for: laneTags, in: context)
        }
    }

    private func explore(_ tag: String) async {
        exploring = tag
        defer { exploring = nil }
        await model.exploreTag(tag)
    }
}

/// The whole catalog: every tag seen, with how many posts carried it.
struct TagCatalogView: View {
    @Environment(ScoutModel.self) private var model
    @Environment(\.modelContext) private var context
    let onPick: (String) -> Void

    @State private var filter = ""
    @State private var records: [(tag: String, count: Int)] = []
    @State private var newTag = ""
    @State private var status: String?

    var body: some View {
        List {
            Section {
                HStack {
                    TextField(LocalizedStringResource("A Medium tag, e.g. engineering-management", comment: "Tag catalog: placeholder of the field for a Medium tag to explore, with an example tag that is not translated."), text: $newTag)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled()
                        .onSubmit { Task { await explore() } }
                        .accessibilityIdentifier("catalog.explore.field")
                    Button(LocalizedStringResource("Explore", comment: "Tag catalog button that reads the typed tag's Medium feed once.")) { Task { await explore() } }
                        .disabled(slug.isEmpty)
                        .accessibilityIdentifier("catalog.explore")
                }
                if let status { Text(status).font(.footnote).foregroundStyle(Color.inkSecondary) }
            } footer: {
                Text("Reads medium.com/feed/tag/… once. Every tag on those posts joins the catalog.", comment: "Tag catalog footer: explains what Explore does. medium.com/feed/tag/ is a web address, not translated.")
            }
            Section {
                ForEach(shown, id: \.tag) { entry in
                    Button { onPick(entry.tag) } label: {
                        HStack {
                            Text(verbatim: entry.tag).foregroundStyle(Color.ink)
                            Spacer()
                            Text(entry.count, format: .number).monospacedDigit().foregroundStyle(Color.inkSecondary)
                        }
                    }
                }
            } header: {
                MonoLabel(LocalizedStringResource("\(records.count) tags seen · posts carrying each", comment: "Tag catalog: section header. %lld is how many tags Scout has seen; each row shows how many posts carried it."))
            }
        }
        .searchable(text: $filter, prompt: LocalizedStringResource("Filter tags", comment: "Tag catalog: placeholder of the search field that filters the tag list."))
        .navigationTitle(LocalizedStringResource("Tag catalog", comment: "Navigation title of the tag catalog, every tag Scout has seen."))
        .task(id: model.catalogVersion) {
            records = TagCatalogStore.all(context, limit: 2_000).map { ($0.tag, $0.postCount) }
        }
    }

    private var slug: String {
        newTag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().replacingOccurrences(of: " ", with: "-")
    }

    private var shown: [(tag: String, count: Int)] {
        filter.isEmpty ? records : records.filter { $0.tag.contains(filter.lowercased()) }
    }

    private func explore() async {
        let tag = slug
        guard !tag.isEmpty else { return }
        status = String(localized: "Reading the \(tag) feed…", comment: "Tag catalog status while a tag's Medium feed loads. %@ is the tag.")
        let inserted = await model.exploreTag(tag)
        status = String(localized: "\(inserted) new posts from \(tag).", comment: "Tag catalog status after exploring a tag. The first placeholder is how many new posts were stored, the second is the tag.")
        newTag = ""
    }
}
