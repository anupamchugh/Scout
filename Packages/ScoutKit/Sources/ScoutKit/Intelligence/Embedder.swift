//
//  Embedder.swift
//  ScoutKit
//

import Accelerate
import Foundation
import NaturalLanguage
import Synchronization

/// On-device text similarity for the semantic match signal.
public enum Embedder {

    /// Loaded once: building the sentence embedding takes seconds, and every swipe and score asks for vectors.
    /// The lock keeps one caller in the model at a time.
    private static let sentence = Mutex<NLEmbedding?>(NLEmbedding.sentenceEmbedding(for: .english))

    /// Cosine similarity of each text to `theme`, clamped to 0...1. Empty when no embedding is available.
    @concurrent
    public static func similarities(_ texts: [String: String], to theme: String) async -> [String: Double] {
        guard let target = vector(theme) else { return [:] }
        return await similarities(texts, toVector: target)
    }

    /// Cosine similarity of each text to an existing vector (the liked-items centroid), clamped to 0...1.
    @concurrent
    public static func similarities(_ texts: [String: String], toVector target: [Double]) async -> [String: Double] {
        var result: [String: Double] = [:]
        for (key, text) in texts {
            if Task.isCancelled { return [:] }
            guard let vector = vector(text), vector.count == target.count else { continue }
            result[key] = max(0, min(1, cosine(vector, target)))
        }
        return result
    }

    public static func vector(_ text: String) -> [Double]? {
        sentence.withLock { $0?.vector(for: text) }
    }

    public static func cosine(_ a: [Double], _ b: [Double]) -> Double {
        let denominator = (vDSP.sumOfSquares(a) * vDSP.sumOfSquares(b)).squareRoot()
        return denominator == 0 ? 0 : vDSP.dot(a, b) / denominator
    }
}
