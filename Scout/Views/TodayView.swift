//
//  TodayView.swift
//  Scout
//

import ScoutKit
import SwiftData
import SwiftUI

struct TodayView: View {
    @Environment(ScoutModel.self) private var model
    @Query(filter: #Predicate<Decision> { $0.verdictRaw == "shortlist" }) private var shortlisted: [Decision]
    @Query(filter: #Predicate<StoryPick> { $0.verdictRaw == "shortlist" }) private var shortlistedStories: [StoryPick]
    @Query(sort: \Lane.position) private var lanes: [Lane]

    @State private var showsSettings = false
    @State private var showsPackPicker = false
    @State private var showsNewLane = false
    @State private var showsAddSite = false
    @State private var showsNewTopic = false
    @State private var asking: AskSubject?
    @State private var threadBrief: ThreadBriefItem?
    @State private var reading: ReaderItem?

    private var shortlistCount: Int { shortlisted.count + shortlistedStories.count }
    private var deckCount: Int { model.mode == .writers ? model.deck.count : model.storyDeck.count }

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 14) {
            header
            Picker(LocalizedStringResource("Deck", comment: "Today screen: label of the segmented picker that switches the swipe deck between stories and writers."), selection: $model.mode) {
                ForEach(DeckMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("today.mode")

            if deckCount == 0 {
                Spacer()
                if model.isLoading {
                    ProgressView(LocalizedStringResource("Reading Medium RSS…", comment: "Today screen: progress label while Scout fetches the lane's Medium RSS feeds.")).frame(maxWidth: .infinity)
                } else {
                    ContentUnavailableView(model.mode == .writers ? LocalizedStringResource("No writers left", comment: "Today screen empty state title when every writer card in the deck has been swiped.") : LocalizedStringResource("No stories left", comment: "Today screen empty state title when every story card in the deck has been swiped."),
                                           systemImage: "rectangle.stack",
                                           description: Text("Try a longer window or another lane.", comment: "Today screen empty state description: suggests picking a longer time window or another lane."))
                }
                Spacer()
            } else if model.mode == .writers {
                SwipeDeck(items: model.deck, onDecide: { model.decide($0, $1) }) { candidate in
                    if candidate.authorKey.hasPrefix("hn:") {
                        HNPersonCard(candidate: candidate, stats: model.hnStats[candidate.authorKey], why: model.whyLines[candidate.authorKey],
                                     onAsk: { asking = .writer(candidate) }, onThreadBrief: { threadBrief = ThreadBriefItem(id: $0) })
                    } else {
                    AuthorCard(candidate: candidate, why: model.whyLines[candidate.authorKey],
                               stats: model.authorStats[candidate.authorKey], onAsk: { asking = .writer(candidate) },
                               onRead: { reading = ReaderItem(id: candidate.bestPost.guid, subject: .writer(candidate)) },
                               site: model.siteContext(for: candidate.bestPost))
                        .contextMenu {
                            Button(LocalizedStringResource("Block \(candidate.name)", comment: "Context menu action on a writer card in Today that hides this writer from future decks. %@ is the writer's name."), systemImage: "hand.raised", role: .destructive) { model.block(candidate) }
                        }
                    }
                }
            } else {
                let laneTags = model.activeLane.tags
                let visual = model.activePack.isVisual
                SwipeDeck(items: model.storyDeck, onDecide: { model.decideStory($0, $1) }) { story in
                    StoryCardView(story: story, laneTags: laneTags, why: model.storyWhyLines[story.id], imageFirst: visual,
                              avatarURL: model.avatars[story.post.authorKey], onAsk: { asking = .story(story) },
                              site: model.siteContext(for: story.post),
                              onRead: { reading = ReaderItem(id: story.id, subject: .story(story)) },
                              onThreadBrief: { threadBrief = ThreadBriefItem(id: $0) })
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
        .background(Color.paper.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ScoutComposerBar()
        }
        .task(id: "\(model.activePack.id)|\(model.activeLaneName)|\(model.window.rawValue)") { await model.loadDeck() }
        .sheet(isPresented: $showsSettings) { SettingsView() }
        .sheet(isPresented: $showsPackPicker) { PackPickerView() }
        .sheet(isPresented: $showsNewLane) { NewLaneView() }
        .sheet(isPresented: $showsAddSite) { AddSiteView() }
        .sheet(isPresented: $showsNewTopic) { NewTopicLaneView() }
        .sheet(item: $asking) { AskSheet(subject: $0) }
        .sheet(item: $threadBrief) { ThreadBriefView(storyID: $0.id) }
        .sheet(item: $reading) { ReaderView(guid: $0.id, askSubject: $0.subject) }
        .onAppear { showsPackPicker = model.needsPackChoice }
        .task(id: model.deck.first?.id) { if let top = model.deck.first { await model.ensureStats(for: top) } }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Today", comment: "Large title at the top of the Today screen (the swipe deck).").font(.largeTitle.bold()).foregroundStyle(Color.ink)
                laneMenu
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                Button { showsSettings = true } label: {
                    Text(model.activePack.name)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                }
                .glassEffect(.regular.interactive(), in: .capsule)
                .accessibilityIdentifier("today.packChip")
                .accessibilityHint(Text("Opens settings to switch role pack", comment: "VoiceOver hint on the role pack chip in the Today header."))
                Text("\(shortlistCount) shortlisted", comment: "Today header capsule. %lld is the number of writers and stories on the shortlist.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.scoutGreen)
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .glassEffect(.regular.tint(.scoutGreen.opacity(0.15)), in: .capsule)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: shortlistCount)
                    .accessibilityIdentifier("today.shortlistCount")
            }
        }
        .padding(.top, 8)
    }

    /// The lane switcher: a visible capsule listing "All my lanes" and every lane in the pack.
    private var laneMenu: some View {
        @Bindable var model = model
        return Menu {
            Picker(LocalizedStringResource("Lane", comment: "Lane menu in Today: label of the picker that chooses which lane fills the deck."), selection: $model.activeLaneName) {
                Label(LocalizedStringResource("All my lanes", comment: "Lane menu option that combines every lane in the active role pack into one deck."), systemImage: "square.stack.3d.up").tag(ScoutModel.allLanes)
                ForEach(lanes.filter { $0.packID == model.activePack.id }) { Text($0.name).tag($0.name) }
            }
            Button(LocalizedStringResource("New lane…", comment: "Lane menu action in Today: opens the sheet that makes a lane from tags."), systemImage: "plus") { showsNewLane = true }
            Button(LocalizedStringResource("New topic…", comment: "Lane menu action in Today: opens the sheet that makes a lane from a topic written in your own words."), systemImage: "sparkle.magnifyingglass") { showsNewTopic = true }
            Button(LocalizedStringResource("Add a site…", comment: "Lane menu action in Today: opens the sheet that adds a website's feed as a lane."), systemImage: "globe") { showsAddSite = true }
            Picker(LocalizedStringResource("Window", comment: "Lane menu in Today: label of the picker for how far back the deck looks for posts."), selection: $model.window) {
                ForEach(DeckWindow.allCases) { Text($0.title).tag($0) }
            }
            if !model.suggestedPairs.isEmpty {
                Section(LocalizedStringResource("Suggested lanes · tags seen together", comment: "Lane menu section header listing pairs of tags that often appear on the same posts.")) {
                    ForEach(model.suggestedPairs, id: \.pair) { entry in
                        Button(LocalizedStringResource("\(entry.pair.label) (\(entry.count) posts)", comment: "Lane menu button that adds a suggested lane. The first placeholder is the two tags joined, the second is how many posts carry both."), systemImage: "plus") { model.addLane(from: entry.pair) }
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: model.isAllLanes ? "square.stack.3d.up" : "line.3.horizontal.decrease")
                (model.isAllLanes ? Text("All my lanes", comment: "Lane capsule in the Today header when every lane is combined.") : Text(verbatim: model.activeLaneName)).lineLimit(1)
                Text("· \(deckCount)", comment: "Lane capsule in the Today header: cards left in the deck, after a middle dot. %lld is the count. Usually left as is.").foregroundStyle(Color.inkSecondary).monospacedDigit()
                Image(systemName: "chevron.down").font(.caption2.weight(.bold))
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
        .accessibilityIdentifier("today.lanePicker")
        .accessibilityLabel(Text("Lane: \(model.activeLaneName), \(deckCount) cards", comment: "VoiceOver label for the lane capsule in Today. The first placeholder is the lane name, the second is the number of cards left."))
    }
}

struct ReaderItem: Identifiable {
    let id: String
    let subject: AskSubject
}

struct ThreadBriefItem: Identifiable {
    let id: Int
}

/// Paste a site; Scout finds its RSS or Atom feeds and adds one as a lane.
struct AddSiteView: View {
    @Environment(ScoutModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var feeds: [DiscoveredFeed] = []
    @State private var message: String?
    @State private var searching = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(LocalizedStringResource("swiftbysundell.com", comment: "Add a site sheet: placeholder in the address field, an example blog domain. Not translated."), text: $address)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .keyboardType(.URL)
                        #endif
                        .onSubmit { Task { await find() } }
                        .accessibilityIdentifier("addSite.address")
                    Button(searching ? LocalizedStringResource("Looking for feeds…", comment: "Add a site sheet: button title while Scout searches the site for RSS or Atom feeds.") : LocalizedStringResource("Find feeds", comment: "Add a site sheet: button that searches the typed site for RSS or Atom feeds."), systemImage: "magnifyingglass") { Task { await find() } }
                        .disabled(address.isEmpty || searching)
                        .accessibilityIdentifier("addSite.find")
                } footer: {
                    Text("Scout reads the page's own feed links, follows redirects and tries common feed paths. Optional lanes: Hacker News, Show HN and Apple developer news are already in the Engineering pack.", comment: "Add a site sheet footer: explains how Scout finds a site's feeds and which lanes the Engineering pack already has.")
                }
                if let message { Section { Text(message).foregroundStyle(Color.inkSecondary) } }
                if !feeds.isEmpty {
                    Section {
                        ForEach(feeds) { feed in
                            Button {
                                model.addSite(feed, name: feed.title)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(feed.title).font(.headline)
                                    Text(feed.url.absoluteString).font(.caption).foregroundStyle(Color.inkSecondary)
                                }
                            }
                            .accessibilityIdentifier("addSite.result")
                        }
                    } header: { MonoLabel(LocalizedStringResource("Feeds found · tap to add as a lane", comment: "Add a site sheet: section header above the feeds found on the site; tapping one adds it as a lane.")) }
                }
            }
            .navigationTitle(LocalizedStringResource("Add a site", comment: "Navigation title of the sheet that adds a website's feed as a lane."))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(LocalizedStringResource("Cancel", comment: "Toolbar button that closes the Add a site sheet without adding anything.")) { dismiss() } } }
        }
    }

    private func find() async {
        searching = true
        defer { searching = false }
        message = nil
        do {
            feeds = try await FeedDiscovery.find(address)
        } catch FeedDiscoveryError.notAWebAddress {
            message = "That doesn't look like a web address."
        } catch FeedDiscoveryError.unreachable(let reason) {
            message = reason
        } catch {
            feeds = []
            message = "No RSS or Atom feed found on that site."
        }
    }
}

/// Make a lane from tags seen this week and from tag pairs that keep appearing together.
struct NewLaneView: View {
    @Environment(ScoutModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var theme = ""
    @State private var picked: [String] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(LocalizedStringResource("Name", comment: "New lane sheet: text field for the lane's name."), text: $name)
                    TextField(LocalizedStringResource("What it's about (optional)", comment: "New lane sheet: optional text field describing the lane's theme, used to explain matches."), text: $theme, axis: .vertical)
                }
                if !model.suggestedPairs.isEmpty {
                    Section {
                        FlowLayout(spacing: 6) {
                            ForEach(model.suggestedPairs, id: \.pair) { entry in
                                tagButton(entry.pair.label, isOn: picked.contains(entry.pair.first) && picked.contains(entry.pair.second)) {
                                    for tag in [entry.pair.first, entry.pair.second] where !picked.contains(tag) { picked.append(tag) }
                                    if name.isEmpty { name = entry.pair.label }
                                }
                            }
                        }
                    } header: { MonoLabel(LocalizedStringResource("Suggested pairs", comment: "New lane sheet: section header above tag pairs that often appear together.")) }
                }
                Section {
                    FlowLayout(spacing: 6) {
                        ForEach(model.tagCloud, id: \.tag) { entry in
                            tagButton("\(entry.tag) \(entry.count)", isOn: picked.contains(entry.tag)) {
                                if let index = picked.firstIndex(of: entry.tag) { picked.remove(at: index) } else { picked.append(entry.tag) }
                            }
                        }
                    }
                } header: { MonoLabel(LocalizedStringResource("Tags this week", comment: "New lane sheet: section header above the tags seen on this week's posts, each with a post count.")) }
                if !picked.isEmpty {
                    PotentialTagsSection(laneTags: Set(picked), picked: Set(picked)) { tag in
                        if let index = picked.firstIndex(of: tag) { picked.remove(at: index) } else { picked.append(tag) }
                    }
                }
            }
            .navigationTitle(LocalizedStringResource("New lane", comment: "Navigation title of the sheet that makes a lane from tags."))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(LocalizedStringResource("Cancel", comment: "Toolbar button that closes the New lane sheet without adding a lane.")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringResource("Add", comment: "New lane sheet: confirm button that adds the lane with the picked tags.")) {
                        model.addLane(name: name.isEmpty ? picked.prefix(2).joined(separator: " + ") : name, tags: picked, theme: theme)
                        dismiss()
                    }
                    .disabled(picked.isEmpty)
                }
            }
        }
    }

    private func tagButton(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { FilterCapsuleLabel(title: title, isOn: isOn) }.buttonStyle(.plain)
    }

}
