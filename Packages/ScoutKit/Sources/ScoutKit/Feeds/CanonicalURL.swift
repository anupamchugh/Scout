//
//  CanonicalURL.swift
//  ScoutKit
//
//  One address per story, so the same post found through Medium tags, a publication and Hacker News is stored once.
//

import Foundation

public enum CanonicalURL {

    /// Query keys that only say where a click came from.
    static func isTracking(_ name: String) -> Bool {
        let key = name.lowercased()
        return key.hasPrefix("utm_") || ["source", "ref", "ref_src", "feature", "fbclid", "gclid", "mc_cid", "mc_eid", "sk"].contains(key)
    }

    /// Lowercased host without `www.`, no fragment, no tracking parameters, no trailing slash (except the root).
    /// The scheme and every other query parameter (`item?id=`, `watch?v=`) stay.
    public static func canonical(_ url: URL) -> URL {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        if let host = parts.host?.lowercased() { parts.host = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host }
        parts.fragment = nil
        let kept = (parts.queryItems ?? []).filter { !isTracking($0.name) }
        parts.queryItems = kept.isEmpty ? nil : kept
        if parts.path.count > 1, parts.path.hasSuffix("/") { parts.path.removeLast() }
        return parts.url ?? url
    }
}
