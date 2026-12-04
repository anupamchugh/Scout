//
//  DraftConversation.swift
//  Scout
//
//  One draft, one session: the outreach note or issue intro streams in as it is written, and a follow-up such as
//  "Shorter" is the next turn of the same session, so the model sees the draft it is changing.
//  Same shape as AlcorKit's `ModelConversation` (one streamed session per chat), kept local because Scout is public
//  and AlcorKit is not. Nothing here sends anything anywhere: drafts stay on screen for the editor to edit.
//

import Foundation
import FoundationModels

@MainActor
final class DraftConversation {
    let session: LanguageModelSession

    init(_ session: LanguageModelSession) {
        self.session = session
    }

    var isResponding: Bool { session.isResponding }
    /// Every turn so far; a follow-up's prompt lands after the draft it revises.
    var transcript: Transcript { session.transcript }

    /// Call when the draft UI appears, not right before a send.
    func prewarm() {
        session.prewarm()
    }

    /// Streams a `@Generable` reply; each element is the value so far. Cancelling the consumer stops the reply.
    func send<Value: Generable>(_ prompt: String, generating type: Value.Type,
                                options: GenerationOptions) -> AsyncThrowingStream<Value.PartiallyGenerated, any Error>
    where Value.PartiallyGenerated: Sendable {
        let session = session
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await snapshot in session.streamResponse(to: prompt, generating: type, options: options) {
                        continuation.yield(snapshot.content)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
