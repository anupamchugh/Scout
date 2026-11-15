//
//  MacRootView.swift
//  Scout (macOS)
//
//  Three columns: lanes and the desk (sidebar), a ranked list (content), the selected card (detail).
//  The list order, ranks and scores come straight from ScoutModel's ranking code; the model only writes
//  the "why" line shown in the detail.
//

import ScoutKit
import SwiftData
import SwiftUI

enum MacSection: Hashable {
    case lane(String)
    case shortlist
    case issue
    case compare
    case search
}

/// A sheet the window can show; one at a time.
enum MacSheet: Identifiable {
    case newLane, newTopic, addSite, packPicker
    case ask(AskSubject)
    case read(ReaderItem)
    case threadBrief(Int)

    var id: String {
        switch self {
        case .newLane: "newLane"
        case .newTopic: "newTopic"
        case .addSite: "addSite"
        case .packPicker: "packPicker"
        case .ask(let subject): "ask:\(subject.id)"
        case .read(let item): "read:\(item.id)"
        case .threadBrief(let id): "thread:\(id)"
        }
    }
}

struct MacRootView: View {
    @Environment(ScoutModel.self) private var model
    @State private var navigator = Navigator.shared
    @State private var section: MacSection? = MacRootView.startSection
    @State private var selection: String?
    @State private var sheet: MacSheet?
    @State private var searchTag: String?
    @State private var refreshes = 0
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        NavigationSplitView {
            MacSidebar(section: $section, sheet: $sheet)
                .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
        } content: {
            content
                .navigationSplitViewColumnWidth(min: 320, ideal: 400, max: 560)
        } detail: {
            detail
        }
        .focusedSceneValue(\.macSection, $section)
        .sheet(item: $sheet) { sheet in
            sheetView(sheet).frame(minWidth: 540, idealWidth: 600, minHeight: 520, idealHeight: 640)
        }
        .onAppear {
            if model.needsPackChoice { sheet = .packPicker }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-openSettings") { openSettings() }
            #endif
        }
        .onChange(of: section) { _, section in
            if case .lane(let name) = section, model.activeLaneName != name {
                model.activeLaneName = name
                selection = nil
            }
        }
        .onChange(of: model.activeLaneName) { _, name in
            if case .lane = section { section = .lane(name) }
        }
        // App Intents ("Show my shortlist") pick a tab; the Mac maps it to a section.
        .onChange(of: navigator.tab) { _, tab in
            switch tab {
            case .today: section = .lane(model.activeLaneName)
            case .shortlist: section = .shortlist
            case .compare: section = .compare
            case .search: section = .search
            }
        }
        .task(id: "\(model.activePack.id)|\(model.activeLaneName)|\(model.window.rawValue)|\(refreshes)") {
            await model.loadDeck()
            #if DEBUG
            model.makeDemoDecisions()
            #endif
        }
    }

    @ViewBuilder
    private var content: some View {
        switch section ?? .lane(model.activeLaneName) {
        case .lane:
            MacDeckList(selection: $selection, refresh: { refreshes += 1 })
        case .shortlist:
            ShortlistView()
        case .issue:
            MacIssueColumn()
        case .compare:
            CompareView()
        case .search:
            SearchView(tag: $searchTag)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch section ?? .lane(model.activeLaneName) {
        case .lane:
            MacCardDetail(selection: $selection, sheet: $sheet)
        case .shortlist:
            MacIssueColumn()
        case .issue:
            MacIssuePreview()
        case .compare:
            ContentUnavailableView(LocalizedStringResource("Publication vs publication", comment: "Mac Compare section placeholder title before two publications are picked."), systemImage: "chart.bar.xaxis",
                                   description: Text("Pick two publications and compare them on device.", comment: "Mac Compare section placeholder description."))
        case .search:
            NavigationStack {
                TagCatalogView { picked in searchTag = searchTag == picked ? nil : picked }
            }
        }
    }

    @ViewBuilder
    private func sheetView(_ sheet: MacSheet) -> some View {
        switch sheet {
        case .newLane: NewLaneView()
        case .newTopic: NewTopicLaneView()
        case .addSite: AddSiteView()
        case .packPicker: PackPickerView()
        case .ask(let subject): AskSheet(subject: subject)
        case .read(let item): ReaderView(guid: item.id, askSubject: item.subject)
        case .threadBrief(let id): ThreadBriefView(storyID: id)
        }
    }

    /// -section shortlist|issue|search opens on that section (debug builds, for screenshots).
    private static var startSection: MacSection {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-section"), i + 1 < args.count {
            switch args[i + 1] {
            case "shortlist": return .shortlist
            case "issue": return .issue
            case "search": return .search
            case "compare": return .compare
            default: break
            }
        }
        if let i = args.firstIndex(of: "-lane"), i + 1 < args.count { return .lane(args[i + 1]) }
        #endif
        return .lane(ScoutModel.allLanes)
    }
}

// MARK: Sidebar

struct MacSidebar: View {
    @Environment(ScoutModel.self) private var model
    @Binding var section: MacSection?
    @Binding var sheet: MacSheet?
    @Query(sort: \Lane.position) private var lanes: [Lane]
    @Query(filter: #Predicate<Decision> { $0.verdictRaw == "shortlist" }) private var shortlisted: [Decision]
    @Query(filter: #Predicate<StoryPick> { $0.verdictRaw == "shortlist" }) private var shortlistedStories: [StoryPick]
    @Query(sort: \IssueDraft.created, order: .reverse) private var issues: [IssueDraft]

    var body: some View {
        List(selection: $section) {
            Section(LocalizedStringResource("Today", comment: "Mac sidebar section header above the lanes.")) {
                Label(LocalizedStringResource("All my lanes", comment: "Mac sidebar row that shows one deck combining every lane."), systemImage: "square.stack.3d.up")
                    .tag(MacSection.lane(ScoutModel.allLanes))
                ForEach(lanes.filter { $0.packID == model.activePack.id }) { lane in
                    Label { Text(verbatim: lane.name) } icon: { Image(systemName: icon(for: lane)) }
                        .tag(MacSection.lane(lane.name))
                }
            }
            if !model.suggestedPairs.isEmpty {
                Section(LocalizedStringResource("Suggested lanes", comment: "Mac sidebar section header above tag pairs that often appear together.")) {
                    ForEach(model.suggestedPairs.prefix(4), id: \.pair) { entry in
                        Button { model.addLane(from: entry.pair) } label: {
                            Label { Text(verbatim: entry.pair.label) } icon: { Image(systemName: "plus.circle") }
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.inkSecondary)
                        .help(LocalizedStringResource("Tags seen together on \(entry.count) posts", comment: "Tooltip on a suggested lane in the Mac sidebar. %lld is how many posts carry both tags."))
                    }
                }
            }
            Section(LocalizedStringResource("Desk", comment: "Mac sidebar section header above Shortlist, Issue, Compare and Search.")) {
                Label(LocalizedStringResource("Shortlist", comment: "Mac sidebar row: the shortlist of kept writers and stories."), systemImage: "checkmark.circle")
                    .badge(shortlisted.count + shortlistedStories.count)
                    .tag(MacSection.shortlist)
                Label { Text(verbatim: issues.first?.title ?? "Issue") } icon: { Image(systemName: "newspaper") }
                    .badge(issues.first?.entries.count ?? 0)
                    .tag(MacSection.issue)
                Label(LocalizedStringResource("Compare", comment: "Mac sidebar row: compare two publications."), systemImage: "chart.bar.xaxis")
                    .tag(MacSection.compare)
                Label(LocalizedStringResource("Search", comment: "Mac sidebar row: search stored writers and posts."), systemImage: "magnifyingglass")
                    .tag(MacSection.search)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) { packBar }
        .toolbar {
            ToolbarItem {
                Menu(LocalizedStringResource("Add", comment: "Mac sidebar toolbar menu that adds a lane, a topic or a site."), systemImage: "plus") {
                    Button(LocalizedStringResource("New Topic…", comment: "Mac Add menu item: make a lane from a topic in your own words."), systemImage: "sparkle.magnifyingglass") { sheet = .newTopic }
                    Button(LocalizedStringResource("New Lane from Tags…", comment: "Mac Add menu item: make a lane by picking tags."), systemImage: "tag") { sheet = .newLane }
                    Button(LocalizedStringResource("Add a Site…", comment: "Mac Add menu item: add a website's feed as a lane."), systemImage: "globe") { sheet = .addSite }
                }
                .help(LocalizedStringResource("Add a lane", comment: "Tooltip of the Mac sidebar Add menu."))
            }
        }
    }

    /// The role pack in use, switchable here or in Settings.
    private var packBar: some View {
        Menu {
            ForEach(PackStore.all) { pack in
                Button { model.switchPack(to: pack) } label: {
                    if pack.id == model.activePack.id { Label(pack.name, systemImage: "checkmark") } else { Text(pack.name) }
                }
            }
            Divider()
            SettingsLink { Text("Settings…", comment: "Mac role pack menu item that opens Settings.") }
        } label: {
            Label { Text(verbatim: model.activePack.name) } icon: { Image(systemName: "person.crop.rectangle.stack") }
                .font(.callout.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .help(LocalizedStringResource("Role pack", comment: "Tooltip of the Mac toolbar menu that switches the role pack."))
    }

    private func icon(for lane: Lane) -> String {
        if lane.tags.contains(where: { $0.contains("ycombinator") || $0.hasPrefix("hn") }) { return "flame" }
        if lane.tags.contains(where: { $0.hasPrefix("http") }) { return "dot.radiowaves.up.forward" }
        return "number"
    }
}

// MARK: Ranked list

struct MacDeckList: View {
    @Environment(ScoutModel.self) private var model
    @Binding var selection: String?
    let refresh: () -> Void

    private var ids: [String] { model.mode == .writers ? model.deck.map(\.id) : model.storyDeck.map(\.id) }

    var body: some View {
        @Bindable var model = model
        List(selection: $selection) {
            if model.mode == .writers {
                ForEach(Array(model.deck.enumerated()), id: \.element.id) { index, candidate in
                    MacWriterRow(rank: index + 1, candidate: candidate, avatar: model.avatars[candidate.authorKey])
                        .tag(candidate.id)
                        .contextMenu {
                            Button(LocalizedStringResource("Shortlist", comment: "Mac deck list context menu: shortlist this writer.")) { model.decide(candidate, .shortlist) }
                            Button(LocalizedStringResource("Add to Issue", comment: "Mac deck list context menu: add this writer to the next newsletter issue.")) { model.decide(candidate, .issue) }
                            Button(LocalizedStringResource("Pass", comment: "Mac deck list context menu: skip this writer.")) { model.decide(candidate, .pass) }
                            Divider()
                            Button(LocalizedStringResource("Block \(candidate.name)", comment: "Mac deck list context menu: hide this writer from future decks. %@ is the writer's name."), role: .destructive) { model.block(candidate) }
                        }
                }
            } else {
                ForEach(Array(model.storyDeck.enumerated()), id: \.element.id) { index, story in
                    MacStoryRow(rank: index + 1, story: story)
                        .tag(story.id)
                        .contextMenu {
                            Button(LocalizedStringResource("Shortlist", comment: "Mac deck list context menu: shortlist this story.")) { model.decideStory(story, .shortlist) }
                            Button(LocalizedStringResource("Add to Issue", comment: "Mac deck list context menu: add this story to the next newsletter issue.")) { model.decideStory(story, .issue) }
                            Button(LocalizedStringResource("Pass", comment: "Mac deck list context menu: skip this story.")) { model.decideStory(story, .pass) }
                        }
                }
            }
        }
        .overlay {
            if ids.isEmpty {
                if model.isLoading {
                    ProgressView(LocalizedStringResource("Reading feeds…", comment: "Mac deck progress label while Scout reads the lane's feeds."))
                } else {
                    ContentUnavailableView(model.mode == .writers ? LocalizedStringResource("No writers left", comment: "Mac deck empty state title when every writer has been decided.") : LocalizedStringResource("No stories left", comment: "Mac deck empty state title when every story has been decided."),
                                           systemImage: "rectangle.stack",
                                           description: Text("Try a longer window or another lane.", comment: "Mac deck empty state description: suggests a longer time window or another lane."))
                }
            }
        }
        .navigationTitle(model.isAllLanes ? Text("All my lanes", comment: "Mac deck navigation title when every lane is combined.") : Text(verbatim: model.activeLaneName))
        .navigationSubtitle(Text("\(ids.count) ranked in code · \(model.window.title)", comment: "Mac deck window subtitle. The first placeholder is the number of cards, the second is the time window, such as Last 7 days."))
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker(LocalizedStringResource("Deck", comment: "Mac deck toolbar: picker label that switches between stories and writers."), selection: $model.mode) {
                    ForEach(DeckMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            ToolbarItem {
                Picker(LocalizedStringResource("Window", comment: "Mac deck toolbar: picker label for how far back the deck reads posts."), selection: $model.window) {
                    ForEach(DeckWindow.allCases) { Text($0.title).tag($0) }
                }
                .help(LocalizedStringResource("How far back to read", comment: "Tooltip of the Mac deck time window picker."))
            }
            ToolbarItem {
                Button(LocalizedStringResource("Refresh", comment: "Mac deck toolbar button that reads the feeds again."), systemImage: "arrow.clockwise", action: refresh)
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(model.isLoading)
                    .help(LocalizedStringResource("Read the feeds again (⌘R)", comment: "Tooltip of the Mac deck Refresh button, with its keyboard shortcut."))
            }
        }
        .onChange(of: ids, initial: true) { _, ids in
            if selection.map({ !ids.contains($0) }) ?? true { selection = ids.first }
        }
    }
}

#if DEBUG
/// -demoDecisions (with -demoData): shortlists and adds a few top writers to the issue once,
/// so screenshots of the shortlist and issue have content without keystrokes.
@MainActor private var madeDemoDecisions = false

extension ScoutModel {
    func makeDemoDecisions() {
        guard usesDemoData, !madeDemoDecisions, deck.count >= 5,
              ProcessInfo.processInfo.arguments.contains("-demoDecisions") else { return }
        madeDemoDecisions = true
        let top = Array(deck.prefix(5))
        decide(top[0], .shortlist)
        decide(top[1], .issue)
        decide(top[2], .shortlist)
        decide(top[3], .issue)
        decide(top[4], .issue)
    }
}
#endif

struct MacWriterRow: View {
    let rank: Int
    let candidate: AuthorCandidate
    let avatar: URL?

    var body: some View {
        HStack(spacing: 10) {
            Text("\(rank)", comment: "Mac deck list: the writer's rank number. Usually left as is.").font(.caption.monospacedDigit()).foregroundStyle(Color.inkSecondary).frame(width: 22, alignment: .trailing)
            Avatar(name: candidate.name, url: avatar ?? candidate.avatarURL, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(verbatim: candidate.name).font(.body.weight(.semibold)).lineLimit(1)
                    if candidate.authorKey.hasPrefix("hn:") { MonoLabel(LocalizedStringResource("HN", comment: "Mac deck list badge marking a Hacker News person. Abbreviation of Hacker News; usually not translated.")) }
                }
                Text(verbatim: candidate.bestPost.title).font(.callout).foregroundStyle(Color.inkSecondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text("\(candidate.score)", comment: "Mac deck list: the writer's match score. Usually left as is.").font(.body.monospacedDigit().weight(.semibold)).foregroundStyle(Color.scoutGreen)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}

struct MacStoryRow: View {
    let rank: Int
    let story: StoryCandidate

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(rank)", comment: "Mac deck list: the story's rank number. Usually left as is.").font(.caption.monospacedDigit()).foregroundStyle(Color.inkSecondary).frame(width: 22, alignment: .trailing)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: story.post.title).font(.body.weight(.semibold)).lineLimit(2)
                Text(verbatim: byline).font(.caption).foregroundStyle(Color.inkSecondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text("\(story.score)", comment: "Mac deck list: the story's match score. Usually left as is.").font(.body.monospacedDigit().weight(.semibold)).foregroundStyle(Color.scoutGreen)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    private var byline: String {
        var parts = [story.post.authorName]
        if story.lanesSurfacing > 1 { parts.append(String(localized: "\(story.lanesSurfacing) lanes", comment: "Mac deck list detail joined with middle dots. %lld is how many of your lanes surfaced this story (2 or more).")) }
        parts.append(story.post.published.formatted(.relative(presentation: .named)))
        return parts.joined(separator: " · ")
    }
}

// MARK: Detail

struct MacCardDetail: View {
    @Environment(ScoutModel.self) private var model
    @Binding var selection: String?
    @Binding var sheet: MacSheet?

    private var writer: AuthorCandidate? {
        model.mode == .writers ? model.deck.first { $0.id == selection } : nil
    }

    private var story: StoryCandidate? {
        model.mode == .stories ? model.storyDeck.first { $0.id == selection } : nil
    }

    var body: some View {
        Group {
            if let writer {
                ScrollView { writerCard(writer).frame(maxWidth: 680).padding(24).frame(maxWidth: .infinity) }
                    .task(id: writer.id) {
                        model.explain(writer)
                        await model.ensureStats(for: writer)
                    }
            } else if let story {
                ScrollView { storyCard(story).frame(maxWidth: 680).padding(24).frame(maxWidth: .infinity) }
                    .task(id: story.id) { model.explain(story) }
            } else {
                ContentUnavailableView(LocalizedStringResource("Pick a card", comment: "Mac detail pane placeholder before a card is selected in the list."), systemImage: "rectangle.stack",
                                       description: Text("Use ↑ and ↓ in the list. ⌘↩ shortlists, ⌘I adds to the issue, ⌘⌫ passes.", comment: "Mac detail pane placeholder: keyboard shortcuts for moving through and deciding cards."))
            }
        }
        .background(Color.paper)
        .toolbar {
            ToolbarItemGroup {
                Button(LocalizedStringResource("Pass", comment: "Mac detail pane button: skip this card."), systemImage: "xmark") { actions?.pass() }
                    .help(LocalizedStringResource("Pass (⌘⌫)", comment: "Tooltip of the Mac detail pane Pass button, with its keyboard shortcut."))
                    .disabled(actions == nil)
                Button(LocalizedStringResource("Add to Issue", comment: "Mac detail pane button: add this card to the next newsletter issue."), systemImage: "newspaper") { actions?.addToIssue() }
                    .help(LocalizedStringResource("Add to the issue (⌘I)", comment: "Tooltip of the Mac detail pane Add to Issue button, with its keyboard shortcut."))
                    .disabled(actions == nil)
                Button(LocalizedStringResource("Shortlist", comment: "Mac detail pane button: shortlist this card."), systemImage: "checkmark") { actions?.shortlist() }
                    .help(LocalizedStringResource("Shortlist (⌘↩)", comment: "Tooltip of the Mac detail pane Shortlist button, with its keyboard shortcut."))
                    .buttonStyle(.glassProminent)
                    .disabled(actions == nil)
            }
        }
        .focusedSceneValue(\.deckActions, actions)
    }

    private func writerCard(_ candidate: AuthorCandidate) -> some View {
        Group {
            if candidate.authorKey.hasPrefix("hn:") {
                HNPersonCard(candidate: candidate, stats: model.hnStats[candidate.authorKey], why: model.whyLines[candidate.authorKey],
                             onAsk: { sheet = .ask(.writer(candidate)) }, onThreadBrief: { sheet = .threadBrief($0) })
            } else {
                AuthorCard(candidate: candidate, why: model.whyLines[candidate.authorKey],
                           stats: model.authorStats[candidate.authorKey], onAsk: { sheet = .ask(.writer(candidate)) },
                           onRead: { sheet = .read(ReaderItem(id: candidate.bestPost.guid, subject: .writer(candidate))) },
                           site: model.siteContext(for: candidate.bestPost))
            }
        }
    }

    private func storyCard(_ story: StoryCandidate) -> some View {
        StoryCardView(story: story, laneTags: model.activeLane.tags, why: model.storyWhyLines[story.id],
                      imageFirst: model.activePack.isVisual, avatarURL: model.avatars[story.post.authorKey],
                      onAsk: { sheet = .ask(.story(story)) }, site: model.siteContext(for: story.post),
                      onRead: { sheet = .read(ReaderItem(id: story.id, subject: .story(story))) },
                      onThreadBrief: { sheet = .threadBrief($0) })
    }

    /// The selected card's actions. After a decision the next card in the ranked order is selected.
    private var actions: DeckActions? {
        if let writer {
            return DeckActions(shortlist: { decide(writer, .shortlist) }, pass: { decide(writer, .pass) },
                               addToIssue: { decide(writer, .issue) },
                               read: { sheet = .read(ReaderItem(id: writer.bestPost.guid, subject: .writer(writer))) },
                               ask: { sheet = .ask(.writer(writer)) })
        }
        if let story {
            return DeckActions(shortlist: { decide(story, .shortlist) }, pass: { decide(story, .pass) },
                               addToIssue: { decide(story, .issue) },
                               read: { sheet = .read(ReaderItem(id: story.id, subject: .story(story))) },
                               ask: { sheet = .ask(.story(story)) })
        }
        return nil
    }

    private func decide(_ candidate: AuthorCandidate, _ verdict: Verdict) {
        let next = following(candidate.id, in: model.deck.map(\.id))
        model.decide(candidate, verdict)
        selection = next
    }

    private func decide(_ story: StoryCandidate, _ verdict: Verdict) {
        let next = following(story.id, in: model.storyDeck.map(\.id))
        model.decideStory(story, verdict)
        selection = next
    }

    private func following(_ id: String, in ids: [String]) -> String? {
        guard let index = ids.firstIndex(of: id) else { return nil }
        return index + 1 < ids.count ? ids[index + 1] : (index > 0 ? ids[index - 1] : nil)
    }
}
