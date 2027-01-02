import Foundation
import SwiftUI

enum AppBrand {
    static let appName = "WristReddit"
    static let platformName = "Reddit"
    static let storagePrefix = "wristreddit.v5"
    static let callbackScheme = "wristreddit"
    static let primaryWebURLString = "https://www.reddit.com/"
    static let loginWebURLString = "https://www.reddit.com/login/"
    static let composeBlankURLString = "https://www.reddit.com/submit"
    static let accentColor = Color(red: 1.0, green: 0.27, blue: 0.0)
    static let inputPlaceholder = "r/subreddit"
    static let inputHint = "e.g. r/applewatch, r/nba, r/technology"
    static let apiTokenTitle = "Reddit OAuth Token (Optional)"
    static let apiTokenPlaceholder = "Paste Reddit OAuth Bearer token"
    static let apiSetupHint = "Sign in directly to your real Reddit account in the Feed tab ($0). Optional RSS / Atom / JSON Feed URL or Reddit OAuth token enables native card mode."

    static var defaultAccounts: [AccountProfile] {
        [
            AccountProfile(label: "Reddit Account", handle: "", colorHex: "ff4500", ephemeralWebSession: false)
        ]
    }

    static let defaultChannels: [FeedChannel] = [
        FeedChannel(title: "Home", query: "best", webURLString: "https://www.reddit.com/", symbolName: "house.fill"),
        FeedChannel(title: "Popular", query: "r/popular", webURLString: "https://www.reddit.com/r/popular/", symbolName: "flame.fill"),
        FeedChannel(title: "r/all", query: "r/all", webURLString: "https://www.reddit.com/r/all/", symbolName: "globe"),
        FeedChannel(title: "Inbox", query: "inbox", webURLString: "https://www.reddit.com/message/inbox", symbolName: "tray.fill"),
        FeedChannel(title: "Saved", query: "saved", webURLString: "https://www.reddit.com/user/me/saved", symbolName: "bookmark.fill")
    ]

    static func searchWebURL(query: String) -> URL? {
        let trimmed = query.trimmed
        guard !trimmed.isEmpty else { return URL(string: "https://www.reddit.com/search/") }
        var comps = URLComponents(string: "https://www.reddit.com/search/")
        comps?.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        return comps?.url
    }

    static func parseChannelInput(_ raw: String) -> FeedChannel? {
        let trimmed = raw.trimmed
        guard !trimmed.isEmpty else { return nil }
        if trimmed.lowercased().hasPrefix("http://") || trimmed.lowercased().hasPrefix("https://") {
            guard let url = URL(string: trimmed), let host = url.host else { return nil }
            let label = url.path.count > 1 ? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")) : host
            return FeedChannel(title: label, query: label, webURLString: trimmed, symbolName: "globe")
        }
        let cleaned = cleanSubreddit(trimmed)
        guard !cleaned.isEmpty else { return nil }
        return FeedChannel(title: "r/\(cleaned)", query: "r/\(cleaned)", webURLString: "https://www.reddit.com/r/\(cleaned)/", symbolName: "bubble.left.and.text.bubble.right.fill")
    }

    static func composeWebURL(text: String, destination: String) -> URL? {
        let sub = cleanSubreddit(destination)
        let base = sub.isEmpty ? composeBlankURLString : "https://www.reddit.com/r/\(sub)/submit"
        var comps = URLComponents(string: base)
        let trimmedText = text.trimmed
        if !trimmedText.isEmpty { comps?.queryItems = [URLQueryItem(name: "title", value: trimmedText)] }
        return comps?.url
    }

    private static func cleanSubreddit(_ raw: String) -> String {
        var sub = raw.trimmed
        if sub.lowercased().hasPrefix("r/") { sub = String(sub.dropFirst(2)) }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))
        return String(sub.unicodeScalars.filter { allowed.contains($0) })
    }
}
