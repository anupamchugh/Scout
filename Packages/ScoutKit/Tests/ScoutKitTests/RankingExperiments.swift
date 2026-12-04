//
//  RankingExperiments.swift
//  ScoutKitTests
//
//  The repeatable ranking eval: every candidate signal scores the same 25 labelled submissions
//  (14 accepted, 11 passed) and the AUC of accepted over passed is printed in one table. 0.5 is a coin flip.
//  Signals that learn from decisions are scored leave-one-out: a piece's own verdict never shapes its score.
//
//  Run: swift test --filter RankingExperiments   (needs ~/Desktop/workspace/WritingCorpus; skipped without it)
//

import Foundation
import NaturalLanguage
import Testing
@testable import ScoutKit

@Suite(.enabled(if: EditorialSubmission.available, "needs ~/Desktop/workspace/WritingCorpus"))
struct RankingExperiments {

    struct Row {
        let name: String
        let auc: Double
    }

    static func auc(_ scores: [Double], _ submissions: [EditorialSubmission]) -> Double {
        let pairs = zip(scores, submissions)
        return SubmissionScoring.auc(positives: pairs.filter { $0.1.accepted }.map(\.0),
                                     negatives: pairs.filter { !$0.1.accepted }.map(\.0))
    }

    /// Mean-pooled contextual (BERT-style) vectors; nil when the assets aren't on this Mac.
    static func contextualVectors(_ texts: [String]) -> [[Double]]? {
        guard let model = NLContextualEmbedding(language: .english), model.hasAvailableAssets, (try? model.load()) != nil
        else { return nil }
        return texts.map { text in
            guard let result = try? model.embeddingResult(for: text, language: .english) else { return [] }
            var sum = [Double](repeating: 0, count: model.dimension)
            var count = 0.0
            result.enumerateTokenVectors(in: text.startIndex..<text.endIndex) { vector, _ in
                for i in sum.indices { sum[i] += vector[i] }
                count += 1
                return true
            }
            return count > 0 ? sum.map { $0 / count } : []
        }
    }

    static func centroid(_ vectors: [[Double]]) -> [Double]? {
        let usable = vectors.filter { !$0.isEmpty }
        guard let first = usable.first else { return nil }
        return usable.dropFirst().reduce(first) { zip($0, $1).map(+) }.map { $0 / Double(usable.count) }
    }

    /// Leave-one-out taste: like-centroid similarity minus pass-centroid similarity, as `Taste` builds them.
    static func looTaste(_ vectors: [[Double]], _ submissions: [EditorialSubmission]) -> [Double] {
        vectors.indices.map { i in
            let others = vectors.indices.filter { $0 != i }
            guard let liked = centroid(others.filter { submissions[$0].accepted }.map { vectors[$0] }),
                  let passed = centroid(others.filter { !submissions[$0].accepted }.map { vectors[$0] }),
                  !vectors[i].isEmpty else { return 0 }
            return Embedder.cosine(vectors[i], liked) - Embedder.cosine(vectors[i], passed)
        }
    }

    /// Titles the owner clapped for or bookmarked on Medium, minus the 25 submissions themselves.
    static func ownerSavedTitles(excluding submissions: [EditorialSubmission], limit: Int = 1500) -> [String] {
        let corpus = EditorialSubmission.corpus
        guard let data = try? Data(contentsOf: corpus.appending(path: "corpus/index.json")),
              let index = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = index["items"] as? [[String: Any]] else { return [] }
        let excluded = Set(submissions.map { $0.title.lowercased() })
        return items.filter { ["clap", "bookmark"].contains($0["kind"] as? String) }
            .compactMap { $0["title"] as? String }
            .filter { !$0.isEmpty && !excluded.contains($0.lowercased()) }
            .suffix(limit)
            .map { $0 }
    }

    /// Deck score adjusted by a `Taste` trained, for each piece, on the other pieces' verdicts.
    static func pipeline(_ deck: [Int], _ vectors: [[Double]], _ subs: [EditorialSubmission]) -> [Double] {
        subs.indices.map { i in
            var taste = Taste()
            for j in subs.indices where j != i { taste.record(tags: [], liked: subs[j].accepted, embedding: vectors[j]) }
            let liked = taste.centroid.map { max(0, min(1, Embedder.cosine(vectors[i], $0))) }
            let passed = taste.passCentroid.map { max(0, min(1, Embedder.cosine(vectors[i], $0))) }
            return Double(taste.adjusted(deck[i], tags: [], similarity: liked, passSimilarity: passed))
        }
    }

    /// Share of random label shuffles whose leave-one-out taste AUC reaches `observed`: how often luck alone does it.
    static func permutationShare(_ vectors: [[Double]], _ subs: [EditorialSubmission], observed: Double, rounds: Int = 500) -> Double {
        var generator = SeededGenerator(seed: 20261204)
        var hits = 0
        for _ in 0..<rounds {
            let labels = subs.map(\.accepted).shuffled(using: &generator)
            let shuffled = zip(subs, labels).map { EditorialSubmission(id: $0.id, title: $0.title, opening: $0.opening, accepted: $1) }
            if Self.auc(Self.looTaste(vectors, shuffled), shuffled) >= observed { hits += 1 }
        }
        return Double(hits) / Double(rounds)
    }

    @Test func printTable() {
        let subs = editorialSubmissions
        #expect(subs.count == 25)
        var rows: [Row] = []

        for pack in [RolePack.engineering, .techWriter] {
            let lanes = pack.laneSpecs
            let baseline = subs.map { Double(SubmissionScoring.score(title: $0.title, text: $0.opening, lanes: lanes).score) }
            rows.append(Row(name: "baseline deck score, \(pack.name)", auc: Self.auc(baseline, subs)))
        }

        let texts = subs.map { "\($0.title). \($0.opening)" }
        let sentence = texts.map { Embedder.vector($0) ?? [] }
        let lanes = RolePack.engineering.laneSpecs
        let laneSentence = lanes.map { Embedder.vector($0.theme) ?? [] }
        rows.append(Row(name: "sentence embedding, best-lane cosine (unrounded)", auc: Self.auc(sentence.map { v in
            laneSentence.map { Embedder.cosine(v, $0) }.max() ?? 0 }, subs)))
        rows.append(Row(name: "sentence embedding, LOO taste (liked − passed)", auc: Self.auc(Self.looTaste(sentence, subs), subs)))

        // Taste exactly as the app learns it from swipes (`Taste.record`) and applies it (`Taste.adjusted`),
        // trained on the other 24 decisions for each piece.
        let deck = subs.map { SubmissionScoring.score(title: $0.title, text: $0.opening, lanes: lanes).score }
        let shipped = Self.auc(Self.pipeline(deck, sentence, subs), subs)
        rows.append(Row(name: "deck score + taste (app pipeline: Taste.adjusted, LOO)", auc: shipped))
        // The gate: the ranking the app ships must beat the lane-topic score alone on the editor's decisions.
        #expect(shipped > Self.auc(deck.map(Double.init), subs))
        // Sensitivity of the contrast shift (Taste.maxContrastShift ships at 20, span 0.1): the same formula by hand.
        let contrast = Self.looTaste(sentence, subs)
        for shift in [0.0, 5, 10, 20, 40] {
            let scores = zip(deck, contrast).map { Double($0) + shift * max(-1, min(1, $1 / Taste.contrastSpan)) }
            rows.append(Row(name: String(format: "  deck + contrast, shift %.0f", shift), auc: Self.auc(scores, subs)))
        }
        let spread = contrast.sorted()
        print(String(format: "  liked − passed similarity: min %.3f, median %.3f, max %.3f", spread[0], spread[spread.count / 2], spread[spread.count - 1]))
        let permutations = Self.permutationShare(sentence, subs, observed: Self.auc(Self.looTaste(sentence, subs), subs))
        print(String(format: "  shuffled-label control: %.1f%% of 500 label shuffles reach the LOO taste AUC", permutations * 100))

        // Slow rows (contextual model, 1,500 saved titles): SCOUT_EVAL_FULL=1.
        if ProcessInfo.processInfo.environment["SCOUT_EVAL_FULL"] == "1" {
            if let contextual = Self.contextualVectors(texts), let laneContextual = Self.contextualVectors(lanes.map(\.theme)) {
                rows.append(Row(name: "contextual embedding, best-lane cosine", auc: Self.auc(contextual.map { v in
                    laneContextual.map { Embedder.cosine(v, $0) }.max() ?? 0 }, subs)))
                rows.append(Row(name: "contextual embedding, LOO taste (liked − passed)", auc: Self.auc(Self.looTaste(contextual, subs), subs)))
            } else {
                rows.append(Row(name: "contextual embedding: assets unavailable", auc: .nan))
            }

            let saved = Self.ownerSavedTitles(excluding: subs)
            if let savedCentroid = Self.centroid(saved.map { Embedder.vector($0) ?? [] }) {
                rows.append(Row(name: "sentence embedding, cosine to \(saved.count) owner claps/bookmarks", auc: Self.auc(sentence.map {
                    $0.isEmpty ? 0 : Embedder.cosine($0, savedCentroid) }, subs)))
            }
        }

        rows.append(Row(name: "opening length (words)", auc: Self.auc(subs.map { Double($0.opening.split(separator: " ").count) }, subs)))
        rows.append(Row(name: "title length (words)", auc: Self.auc(subs.map { Double($0.title.split(separator: " ").count) }, subs)))

        print("RANKING EVAL (n=\(subs.count): \(subs.filter(\.accepted).count) accepted, \(subs.filter { !$0.accepted }.count) passed; 0.5 = coin flip)")
        for row in rows { print(String(format: "  %.3f  %@", row.auc, row.name)) }
    }
}

/// SplitMix64, so the shuffled-label control prints the same number every run.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
