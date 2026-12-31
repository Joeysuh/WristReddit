import Foundation
import SwiftUI

enum AppBrand {
    static let appName = "WristReddit"
    static let primaryActionTitle = "Open Reddit"
    static let primarySymbol = "text.bubble.fill"
    static let primaryURLString = "https://www.reddit.com/"
    static let callbackScheme = "wristreddit"
    static let storagePrefix = "wristreddit"
    static let inputPlaceholder = "r/sub or reddit.com/..."
    static let inputHint = "e.g. r/applewatch, r/technology"
    /// Reddit works logged out, so instant zero-prompt browsing is ON by default.
    static let defaultStaySignedIn = false
    static let accentColor = Color.orange

    static let defaultBookmarks: [FeedBookmark] = [
        FeedBookmark(title: "Reddit Home", urlString: "https://www.reddit.com/", symbolName: "house.fill"),
        FeedBookmark(title: "Popular", urlString: "https://www.reddit.com/r/popular/", symbolName: "flame.fill"),
        FeedBookmark(title: "r/all", urlString: "https://www.reddit.com/r/all/", symbolName: "globe"),
        FeedBookmark(title: "Old Reddit (Login)", urlString: "https://old.reddit.com/", symbolName: "doc.plaintext.fill")
    ]

    static func parseQuickInput(_ raw: String) -> FeedBookmark? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.lowercased().hasPrefix("r/") {
            let sub = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !sub.isEmpty else { return nil }
            let encoded = sub.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? sub
            return FeedBookmark(title: "r/\(sub)", urlString: "https://www.reddit.com/r/\(encoded)/", symbolName: "text.bubble.fill")
        }

        if !trimmed.contains(".") && !trimmed.contains("/") && !trimmed.contains(" ") {
            let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trimmed
            return FeedBookmark(title: "r/\(trimmed)", urlString: "https://www.reddit.com/r/\(encoded)/", symbolName: "text.bubble.fill")
        }

        return FeedBookmark.fromRawURL(trimmed)
    }
}
