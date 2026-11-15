//
//  SettingsView.swift
//  Scout
//

import ScoutKit
import SwiftData
import SwiftUI

/// Pick a role pack at first launch.
struct PackPickerView: View {
    @Environment(ScoutModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Scout reads open feeds and ranks what it finds in code. Pick the kind of scouting you do; you can switch or import another pack later.", comment: "Role pack picker shown on first launch: explains role packs.")
                        .foregroundStyle(Color.inkSecondary)
                }
                ForEach(PackStore.all) { pack in
                    Button {
                        model.switchPack(to: pack)
                        dismiss()
                    } label: {
                        PackRow(pack: pack, isActive: false)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("pack.\(pack.id)")
                }
                Section {
                    Button { importing = true } label: {
                        Label(LocalizedStringResource("Import a pack…", comment: "Role pack picker: button that imports a .scoutpack file."), systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.inkSecondary.opacity(0.5),
                                                                                         style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                } footer: {
                    Text("Your swipes tune the pack: tags you keep rise, tags you pass fall. Scout does this in code, on this device.", comment: "Role pack picker footer: explains that swipes reweight tags on device.")
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.scoutPack, .json]) { result in
                if case .success(let url) = result, let pack = try? PackStore.importPack(from: url) {
                    model.switchPack(to: pack)
                    dismiss()
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle(LocalizedStringResource("What do you scout?", comment: "Navigation title of the role pack picker shown on first launch."))
        }
        .interactiveDismissDisabled()
    }
}

struct PackRow: View {
    let pack: RolePack
    let isActive: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: pack.isVisual ? "paintpalette" : pack.output == .markdownAndHTML ? "text.quote" : "chevron.left.forwardslash.chevron.right")
                .font(.title3)
                .foregroundStyle(Color.scoutGreen)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text(pack.name).font(.headline).foregroundStyle(Color.ink)
                Text(pack.summary).font(.subheadline).foregroundStyle(Color.inkSecondary)
                Text(pack.lanes.map(\.name).joined(separator: " · ")).font(.caption).foregroundStyle(Color.inkSecondary)
            }
            Spacer(minLength: 0)
            if isActive { Image(systemName: "checkmark").foregroundStyle(Color.scoutGreen) }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }
}

struct SettingsView: View {
    @Environment(ScoutModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false
    @State private var importMessage: String?
    @State private var log = ToolCallLog.shared

    private var taste: Taste { ScoutStore.taste(for: model.activePack, in: context).taste }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(PackStore.all) { pack in
                        Button { model.switchPack(to: pack) } label: { PackRow(pack: pack, isActive: pack.id == model.activePack.id) }
                            .buttonStyle(.plain)
                    }
                    Button(LocalizedStringResource("Import a pack…", comment: "Settings, Role pack section: button that imports a .scoutpack file."), systemImage: "square.and.arrow.down") { importing = true }
                    ShareLink(item: model.activePack, preview: SharePreview(model.activePack.name)) {
                        Label(LocalizedStringResource("Share \(model.activePack.name)", comment: "Settings, Role pack section: shares the active pack as a file. %@ is the pack's name."), systemImage: "square.and.arrow.up")
                    }
                    if let importMessage { Text(importMessage).font(.caption).foregroundStyle(Color.inkSecondary) }
                } header: { MonoLabel(LocalizedStringResource("Role pack", comment: "Settings: section header for choosing, importing and sharing role packs.")) }

                Section {
                    let weights = taste.tagWeights.sorted { abs($0.value) != abs($1.value) ? abs($0.value) > abs($1.value) : $0.key < $1.key }
                    LabeledContent(LocalizedStringResource("Swipes", comment: "Settings: label of how many cards you kept and passed in this pack."), value: "\(taste.likes) kept · \(taste.passes) passed")
                    if weights.isEmpty {
                        Text("Swipe a few cards and Scout starts weighting tags you keep or pass.", comment: "Settings: shown before any swipes have tuned the pack.").font(.caption).foregroundStyle(Color.inkSecondary)
                    }
                    ForEach(weights.prefix(8), id: \.key) { tag, weight in
                        LabeledContent(tag) {
                            Text(weight, format: .number.precision(.fractionLength(2)).sign(strategy: .always()))
                                .monospacedDigit()
                                .foregroundStyle(weight >= 0 ? Color.scoutGreen : Color.inkSecondary)
                        }
                    }
                    Button(LocalizedStringResource("Reset what Scout learned", comment: "Settings: destructive button that clears the tag weights learned from swipes."), role: .destructive) {
                        let record = ScoutStore.taste(for: model.activePack, in: context)
                        record.taste = Taste()
                        record.likedPrints = []
                        try? context.save()
                    }
                } header: {
                    MonoLabel(LocalizedStringResource("Learned from swipes · computed in code", comment: "Settings: header above the tag weights learned from swipes."))
                }

                Section {
                    switch ModelAvailability.current {
                    case .available:
                        Label(LocalizedStringResource("Available on this device", comment: "Settings, Apple Intelligence section: the on-device model is available."), systemImage: "checkmark.circle").foregroundStyle(Color.scoutGreen)
                    case .unavailable(let reason):
                        Label(reason, systemImage: "exclamationmark.circle").foregroundStyle(Color.inkSecondary)
                    }
                    Text("On this device, Apple Intelligence writes the “why” lines, outreach and issue drafts, and answers in Ask. It reads only feed text and what Scout stored, through tools that return your data. Code decides every score, count, link and order, and hides any answer with numbers or links that aren't in your data.", comment: "Settings, Apple Intelligence section: explains what the model writes and what code decides.")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                    Text("Private Cloud Compute is off: it needs an entitlement this build doesn't have. Everything runs on device.", comment: "Settings, Apple Intelligence section: explains why Private Cloud Compute is off in this build.")
                        .font(.footnote).foregroundStyle(Color.inkSecondary)
                    NavigationLink(LocalizedStringResource("Evaluations", comment: "Settings row that opens the Evaluations screen with model run ratings.")) { EvaluationsView() }
                } header: { MonoLabel(LocalizedStringResource("Apple Intelligence", comment: "Settings: section header about the on-device model. Apple product name, not translated.")) }

                Section {
                    if log.entries.isEmpty {
                        Text("No tool calls yet.", comment: "Settings debug section: shown before the model has called any tool.").font(.caption).foregroundStyle(Color.inkSecondary)
                    }
                    ForEach(log.entries) { entry in
                        LabeledContent(entry.tool, value: "\(entry.mode.rawValue) · \(entry.at.formatted(date: .omitted, time: .standard))")
                            .font(.caption.monospaced())
                    }
                } header: { MonoLabel(LocalizedStringResource("Model tool calls · debug", comment: "Settings: header of the debug list of tools the model called.")) }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle(LocalizedStringResource("Settings", comment: "Navigation title of the Settings sheet."))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            #if os(iOS)
            .toolbar { Button(LocalizedStringResource("Done", comment: "Toolbar button that closes Settings.")) { dismiss() } }
            #endif
            .fileImporter(isPresented: $importing, allowedContentTypes: [.scoutPack, .json]) { result in
                switch result {
                case .success(let url):
                    do {
                        let pack = try PackStore.importPack(from: url)
                        model.switchPack(to: pack)
                        importMessage = "Imported \(pack.name)."
                    } catch {
                        importMessage = "That file isn't a Scout pack."
                    }
                case .failure:
                    importMessage = nil
                }
            }
        }
    }
}
