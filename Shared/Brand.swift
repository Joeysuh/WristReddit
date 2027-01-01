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
    /// Stay signed in by default so Upvote, Downvote, Comment, Reply, Save & Post persist across opens.
    static let defaultStaySignedIn = true
    static let signedInSubtitle = "Upvote, comment & save"
    static let guestSubtitle = "Instant · browse only"
    static let composeTitle = "Quick Post"
    static let composePlaceholder = "Dictate or type post title..."
    static let composeDestinationPlaceholder: String? = "r/subreddit (optional)"
    static let composeBlankURLString = "https://www.reddit.com/submit"
    static let interactionHint = "Keeps your Reddit login saved so Upvote, Downvote, Comment, Reply & Save work. Tap any comment box to dictate, scribble, or type from iPhone."
    static let accentColor = Color.orange

    static let defaultBookmarks: [FeedBookmark] = [
        FeedBookmark(title: "Reddit Home", urlString: "https://www.reddit.com/", symbolName: "house.fill"),
        FeedBookmark(title: "Popular", urlString: "https://www.reddit.com/r/popular/", symbolName: "flame.fill"),
        FeedBookmark(title: "r/all", urlString: "https://www.reddit.com/r/all/", symbolName: "globe"),
        FeedBookmark(title: "Inbox & Replies", urlString: "https://www.reddit.com/message/inbox/", symbolName: "tray.fill"),
        FeedBookmark(title: "Saved", urlString: "https://www.reddit.com/user/me/saved/", symbolName: "bookmark.fill"),
        FeedBookmark(title: "Old Reddit (Fast)", urlString: "https://old.reddit.com/", symbolName: "doc.plaintext.fill")
    ]

    static func composeURL(text: String, destination: String) -> URL? {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var sub = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        if sub.lowercased().hasPrefix("r/") {
            sub = String(sub.dropFirst(2))
        }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))
        sub = String(sub.unicodeScalars.filter { allowed.contains($0) })

        let base = sub.isEmpty
            ? "https://www.reddit.com/submit"
            : "https://www.reddit.com/r/\(sub)/submit"

        var components = URLComponents(string: base)
        if !trimmedText.isEmpty {
            components?.queryItems = [URLQueryItem(name: "title", value: trimmedText)]
        }
        return components?.url
    }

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
