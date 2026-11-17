import Foundation
import WebKit

/// One explicitly requested metadata lookup. Nothing from the story body is stored here.
struct MediumStoryMetadata {
    let claps: Int?
    let readingMinutes: Double?
    let wordCount: Int?
    let observedAt: Date
}

@MainActor final class MediumStoryMetadataLoader: NSObject, WKNavigationDelegate {
    enum Failure: LocalizedError {
        case invalidID, invalidResponse, wrongStory, http(Int)
        var errorDescription: String? {
            switch self {
            case .invalidID: "This link does not have a recognized Medium story ID."
            case .invalidResponse: "Medium did not return readable story metadata."
            case .wrongStory: "Medium returned a different story."
            case .http(let status): "Medium returned HTTP \(status)."
            }
        }
    }
    private struct Envelope: Decodable {
        let success: Bool
        let payload: Payload
        struct Payload: Decodable { let value: Story }
        struct Story: Decodable { let id: String; let virtuals: Virtuals }
        struct Virtuals: Decodable { let totalClapCount: Int?; let readingTime: Double?; let wordCount: Int? }
    }
    private var webView: WKWebView?
    private var continuation: CheckedContinuation<String, Error>?
    private var timeout: Task<Void, Never>?

    static func storyID(_ text: String) -> String? {
        guard let url = URL(string: text), url.scheme?.lowercased() == "https", let host = url.host?.lowercased(),
              host == "medium.com" || host.hasSuffix(".medium.com"), let last = url.pathComponents.last else { return nil }
        let id = String(last.split(separator: "-").last ?? "").lowercased()
        guard (10...16).contains(id.count), id.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        return id
    }

    private func finish(_ result: Result<String, Error>) {
        guard let pending = continuation else { return }
        continuation = nil; timeout?.cancel(); timeout = nil
        webView?.navigationDelegate = nil; webView = nil
        pending.resume(with: result)
    }

    func fetch(link: String) async throws -> MediumStoryMetadata {
        guard let id = Self.storyID(link) else { throw Failure.invalidID }
        let text: String = try await withCheckedThrowingContinuation { pending in
            continuation = pending
            let web = WKWebView(frame: .zero); webView = web; web.navigationDelegate = self
            let url = URL(string: "https://medium.com/p/\(id)?format=json")!
            web.load(URLRequest(url: url, timeoutInterval: 20))
            timeout = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(25))
                guard !Task.isCancelled else { return }
                self?.finish(.failure(URLError(.timedOut)))
            }
        }
        guard let start = text.firstIndex(of: "{"), let data = String(text[start...]).data(using: .utf8), data.count <= 2_000_000,
              let envelope = try? JSONDecoder().decode(Envelope.self, from: data), envelope.success else { throw Failure.invalidResponse }
        guard envelope.payload.value.id.lowercased() == id else { throw Failure.wrongStory }
        let v = envelope.payload.value.virtuals
        return MediumStoryMetadata(claps: v.totalClapCount.flatMap { $0 >= 0 ? $0 : nil },
            readingMinutes: v.readingTime.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil },
            wordCount: v.wordCount.flatMap { $0 >= 0 ? $0 : nil }, observedAt: .now)
    }
    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if let http = response.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            decisionHandler(.cancel); finish(.failure(Failure.http(http.statusCode)))
        } else { decisionHandler(.allow) }
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript("document.body ? document.body.innerText : ''") { [weak self] result, error in
            Task { @MainActor in
                if let error { self?.finish(.failure(error)) }
                else if let text = result as? String { self?.finish(.success(text)) }
                else { self?.finish(.failure(Failure.invalidResponse)) }
            }
        }
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { finish(.failure(error)) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { finish(.failure(error)) }
}
