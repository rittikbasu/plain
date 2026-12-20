import Foundation

enum Links {
    private static let tracking: Set<String> = [
        "utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content", "utm_id",
        "utm_source_platform", "utm_creative_format", "utm_marketing_tactic",
        "gclid", "dclid", "fbclid", "msclkid", "twclid", "ttclid", "igshid",
        "mc_cid", "mc_eid", "gbraid", "wbraid", "_hsenc", "_hsmi"
    ]
    private static let sensitive: Set<String> = [
        "sig", "signature", "token", "access_token", "auth", "code", "state",
        "key", "api_key", "expires", "policy", "key-pair-id", "hmac", "jwt",
        "oauth_signature", "samlrequest", "samlresponse", "redirect_uri"
    ]

    /// Filter raw fields instead of rebuilding the URL. Preserve order, duplicate
    /// keys, escapes, plus signs and fragments exactly as copied. Never fetch it.
    static func cleaned(_ input: String) -> String? {
        guard input.utf8.count <= 32_768,
              input.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              let url = URLComponents(string: input),
              ["http", "https"].contains(url.scheme?.lowercased()),
              url.host?.isEmpty == false, url.user == nil, url.password == nil,
              let mark = input.firstIndex(of: "?") else { return nil }
        let end = input.firstIndex(of: "#") ?? input.endIndex
        guard mark < end else { return nil }
        let host = url.host!.lowercased()
        func on(_ domain: String) -> Bool { host == domain || host.hasSuffix("." + domain) }
        var removable = tracking
        if on("youtube.com") || on("youtu.be") || on("open.spotify.com") {
            removable.insert("si")
        }
        if on("instagram.com") { removable.insert("igsh") }
        if (on("x.com") || on("twitter.com")), url.path.contains("/status/") {
            removable.formUnion(["s", "t"])
        }
        let fields = input[input.index(after: mark)..<end].split(separator: "&", omittingEmptySubsequences: false)
        var kept: [Substring] = []
        for field in fields {
            let raw = String(field.prefix(while: { $0 != "=" }))
            guard let name = raw.removingPercentEncoding?.lowercased(),
                  !sensitive.contains(name), !name.hasPrefix("x-amz-"), !name.hasPrefix("x-goog-")
            else { return nil }
            if !removable.contains(name) { kept.append(field) }
        }
        guard kept.count < fields.count else { return nil }
        let query = kept.isEmpty ? "" : "?" + kept.joined(separator: "&")
        return String(input[..<mark]) + query + input[end...]
    }
}
