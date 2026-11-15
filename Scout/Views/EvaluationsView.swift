//
//  EvaluationsView.swift
//  Scout
//
//  Every model answer is a ModelRun on this device. This screen compares roles and instruction
//  versions by thumbs-up rate, counts what code rejected, and surfaces "missing info" and empty tool
//  calls as hints about tools Scout still lacks. Nothing leaves the device unless you export it.
//

import CoreTransferable
import ScoutKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// One run as plain JSON, for export and replay.
struct RunRecord: Codable, Equatable, Sendable {
    var date: Date
    var role: String
    var pack: String
    var instructionsVersion: String
    var input: String
    var subjectID: String
    var output: String
    var rejection: String?
    var latency: Double
    var rating: Int
    var reasons: [String]
    var desired: String

    init(_ run: ModelRun) {
        date = run.date
        role = run.role
        pack = run.pack
        instructionsVersion = run.instructionsVersion
        input = run.input
        subjectID = run.subjectID
        output = run.output
        rejection = run.rejection
        latency = run.latency
        rating = run.rating
        reasons = run.reasons
        desired = run.desired
    }

    static func jsonl(_ records: [RunRecord]) -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return records.compactMap { try? encoder.encode($0) }.map { String(decoding: $0, as: UTF8.self) }.joined(separator: "\n") + "\n"
    }

    static func parse(jsonl: String) -> [RunRecord] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return jsonl.split(separator: "\n").compactMap { try? decoder.decode(RunRecord.self, from: Data($0.utf8)) }
    }
}

struct RunsExport: Transferable {
    let records: [RunRecord]
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .plainText) { Data(RunRecord.jsonl($0.records).utf8) }
            .suggestedFileName { _ in "scout-model-runs.jsonl" }
    }
}

struct EvaluationsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ModelRun.date, order: .reverse) private var runs: [ModelRun]
    @State private var log = ToolCallLog.shared
    @State private var confirmDelete = false

    private var byRole: [(role: String, runs: [ModelRun])] {
        Dictionary(grouping: runs, by: \.role).map { ($0.key, $0.value) }.sorted { $0.role < $1.role }
    }

    var body: some View {
        List {
            Section {
                LabeledContent(LocalizedStringResource("Model runs", comment: "Evaluations screen: label of the total number of stored model runs."), value: "\(runs.count)")
                LabeledContent(LocalizedStringResource("Rated", comment: "Evaluations screen: label of how many model runs you rated thumbs up or down."), value: "\(runs.filter { $0.rating != 0 }.count)")
                ShareLink(item: RunsExport(records: runs.filter { $0.rating != 0 }.map(RunRecord.init)),
                          preview: SharePreview(LocalizedStringResource("scout-model-runs.jsonl", comment: "File name in the share sheet preview for the exported model runs. Not translated."))) {
                    Label(LocalizedStringResource("Export rated runs (JSONL)", comment: "Evaluations screen: shares the rated model runs as a JSONL file. JSONL is a file format name, not translated."), systemImage: "square.and.arrow.up")
                }
                .disabled(runs.allSatisfy { $0.rating == 0 })
                Button(LocalizedStringResource("Delete all model runs", comment: "Evaluations screen: destructive button that deletes every stored model run."), systemImage: "trash", role: .destructive) { confirmDelete = true }
            } footer: {
                Text("Runs stay on this device. Export only shares what you choose.", comment: "Evaluations screen footer: privacy note about model runs.")
            }

            ForEach(byRole, id: \.role) { role, runs in
                Section {
                    let up = runs.filter { $0.rating > 0 }.count
                    let down = runs.filter { $0.rating < 0 }.count
                    LabeledContent(LocalizedStringResource("Runs", comment: "Evaluations screen, per role section: label of the number of runs for this role."), value: "\(runs.count)")
                    LabeledContent(LocalizedStringResource("👍 / 👎", comment: "Evaluations screen, per role section: label of thumbs-up and thumbs-down counts. Emoji, usually left as is."), value: "\(up) / \(down)")
                    LabeledContent(LocalizedStringResource("Rejected by code", comment: "Evaluations screen, per role section: label of how many runs code rejected."), value: "\(runs.filter { $0.rejection != nil }.count)")
                    let missing = runs.filter { $0.reasons.contains("Missing info") }.count
                    if missing > 0 {
                        Label(LocalizedStringResource("\(missing) thumbs-down marked “Missing info”: a tool may be missing", comment: "Evaluations screen warning. %lld is how many thumbs-down ratings chose the reason Missing info."), systemImage: "wrench.adjustable")
                            .font(.footnote).foregroundStyle(.orange)
                    }
                    ForEach(versions(runs), id: \.version) { entry in
                        LabeledContent(LocalizedStringResource("Instructions \(entry.version)", comment: "Evaluations screen: label for one version of the model instructions. %@ is the version name."),
                                       value: entry.rated == 0 ? "no ratings" : "\(Int((entry.rate * 100).rounded()))% 👍 of \(entry.rated)")
                            .font(.caption.monospaced())
                    }
                } header: { MonoLabel(role) }
            }

            if !log.emptyOutputs.isEmpty {
                Section {
                    ForEach(log.emptyOutputs.sorted { $0.key < $1.key }, id: \.key) { key, count in
                        LabeledContent(key, value: "empty \(count)×").font(.caption.monospaced())
                    }
                } header: { MonoLabel(LocalizedStringResource("Tools that returned nothing (this session)", comment: "Evaluations screen: section header above model tools that returned empty output this session.")) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.paper)
        .navigationTitle(LocalizedStringResource("Evaluations", comment: "Navigation title of the Evaluations screen with model run ratings."))
        .confirmationDialog(LocalizedStringResource("Delete every model run on this device?", comment: "Title of the confirmation dialog before deleting all model runs."), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(LocalizedStringResource("Delete all", comment: "Destructive button in the confirmation dialog that deletes all model runs."), role: .destructive) {
                try? context.delete(model: ModelRun.self)
                try? context.save()
            }
        }
    }

    /// Thumbs-up rate per instructions version, newest version first.
    private func versions(_ runs: [ModelRun]) -> [(version: String, rated: Int, rate: Double)] {
        Dictionary(grouping: runs, by: \.instructionsVersion).map { version, runs in
            let rated = runs.filter { $0.rating != 0 }
            return (version, rated.count, rated.isEmpty ? 0 : Double(rated.filter { $0.rating > 0 }.count) / Double(rated.count))
        }.sorted { $0.version < $1.version }
    }
}
