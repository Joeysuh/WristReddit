import Foundation
import SwiftUI

enum AppBrand {
    static let appName = "WristReddit"
    static let platformName = "Reddit"
    static let storagePrefix = "wristreddit.v2"
    static let callbackScheme = "wristreddit"
    static let primaryWebURLString = "https://www.reddit.com/"
    static let composeBlankURLString = "https://www.reddit.com/submit"
    static let accentColor = Color(red: 1.0, green: 0.27, blue: 0.0)
    static let inputPlaceholder = "r/subreddit"
    static let inputHint = "e.g. r/applewatch, r/pics, r/BeAmazed"
    static let apiTokenTitle = "Reddit OAuth Token (Optional)"
    static let apiTokenPlaceholder = "Paste Reddit OAuth Bearer token"
    static let apiSetupHint = "Add a Reddit OAuth token or custom JSON feed URL for your live zero-URL-bar native feed. Without a token, WristReddit shows a local preview + 1-tap Live Web mode."

    static let defaultChannels: [FeedChannel] = [
        FeedChannel(title: "Home", query: "best", webURLString: "https://www.reddit.com/", symbolName: "house.fill"),
        FeedChannel(title: "Popular", query: "r/popular", webURLString: "https://www.reddit.com/r/popular/", symbolName: "flame.fill"),
        FeedChannel(title: "r/all", query: "r/all", webURLString: "https://www.reddit.com/r/all/", symbolName: "globe"),
        FeedChannel(title: "r/pics", query: "r/pics", webURLString: "https://www.reddit.com/r/pics/", symbolName: "photo.fill"),
        FeedChannel(title: "r/BeAmazed", query: "r/BeAmazed", webURLString: "https://www.reddit.com/r/BeAmazed/", symbolName: "sparkles")
    ]

    static func parseChannelInput(_ raw: String) -> FeedChannel? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.lowercased().hasPrefix("http://") || trimmed.lowercased().hasPrefix("https://") {
            guard let url = URL(string: trimmed), let host = url.host else { return nil }
            let label = url.path.count > 1 ? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")) : host
            return FeedChannel(title: label, query: label, webURLString: trimmed, symbolName: "globe")
        }

        var sub = trimmed
        if sub.lowercased().hasPrefix("r/") {
            sub = String(sub.dropFirst(2))
        }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))
        sub = String(sub.unicodeScalars.filter { allowed.contains($0) })
        guard !sub.isEmpty else { return nil }

        return FeedChannel(
            title: "r/\(sub)",
            query: "r/\(sub)",
            webURLString: "https://www.reddit.com/r/\(sub)/",
            symbolName: "text.bubble.fill"
        )
    }

    static func composeWebURL(text: String, destination: String) -> URL? {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var sub = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        if sub.lowercased().hasPrefix("r/") {
            sub = String(sub.dropFirst(2))
        }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))
        sub = String(sub.unicodeScalars.filter { allowed.contains($0) })
        let base = sub.isEmpty ? "https://www.reddit.com/submit" : "https://www.reddit.com/r/\(sub)/submit"
        var comps = URLComponents(string: base)
        if !trimmedText.isEmpty {
            comps?.queryItems = [URLQueryItem(name: "title", value: trimmedText)]
        }
        return comps?.url
    }

    static let previewPosts: [SocialPost] = [
        SocialPost(
            id: "t3_wr_preview_1",
            author: "u/volcano_cam",
            handle: "r/natureismetal",
            isVerified: false,
            avatarInitials: "NM",
            avatarColorHex: "dc2626",
            community: "r/natureismetal",
            relativeTime: "3h",
            title: "Molten lava lake churning inside Kīlauea crater (50x timelapse)",
            body: "Captured by the USGS Hawaiian Volcano Observatory showing tectonic-like crust motion across the summit lava lake.",
            imageURLString: nil,
            videoURLString: "https://images-assets.nasa.gov/video/GSFC_20160426_SDO_m12224_SolarFlare/GSFC_20160426_SDO_m12224_SolarFlare~mobile.mp4",
            videoDurationLabel: "0:41",
            webURLString: "https://www.reddit.com/r/natureismetal/",
            likeCount: 24810,
            commentCount: 742,
            repostCount: 0,
            isLiked: false,
            isDownvoted: false,
            isReposted: false,
            isBookmarked: false,
            isRepostItem: false,
            comments: [
                SocialComment(author: "u/geo_nerds", handle: "u/geo_nerds", text: "Watching plate tectonics happen in miniature at 50x speed never gets old.", relativeTime: "2h", score: 1840, depth: 0),
                SocialComment(author: "u/kilauea_local", handle: "u/kilauea_local", text: "The glow against the night clouds from the rim overlook is surreal in person.", relativeTime: "1h", score: 612, depth: 1)
            ]
        ),
        SocialPost(
            id: "t3_wr_preview_2",
            author: "u/banff_trail",
            handle: "r/EarthPorn",
            isVerified: false,
            avatarInitials: "EP",
            avatarColorHex: "059669",
            community: "r/EarthPorn",
            relativeTime: "5h",
            title: "Mirror-still morning at Moraine Lake, Banff National Park [OC]",
            body: "Got up at 4:45 AM before any wind hit the valley. Worth every minute of the hike up the rockpile.",
            imageURLString: "https://upload.wikimedia.org/wikipedia/commons/thumb/c/c5/Moraine_Lake_17092005.jpg/640px-Moraine_Lake_17092005.jpg",
            videoURLString: nil,
            videoDurationLabel: nil,
            webURLString: "https://www.reddit.com/r/EarthPorn/",
            likeCount: 18240,
            commentCount: 319,
            repostCount: 0,
            isLiked: false,
            isDownvoted: false,
            isReposted: false,
            isBookmarked: false,
            isRepostItem: false,
            comments: [
                SocialComment(author: "u/rockies_hiker", handle: "u/rockies_hiker", text: "That glacial turquoise color never looks real until you see it yourself.", relativeTime: "4h", score: 490, depth: 0)
            ]
        ),
        SocialPost(
            id: "t3_wr_preview_3",
            author: "u/space_digest",
            handle: "r/BeAmazed",
            isVerified: false,
            avatarInitials: "BA",
            avatarColorHex: "ff4500",
            community: "r/BeAmazed",
            relativeTime: "7h",
            title: "Night launch of Falcon 9 lighting up the Atlantic coast",
            body: "Watch the exhaust plume expand as the first stage climbs above the clouds.",
            imageURLString: nil,
            videoURLString: "https://images-assets.nasa.gov/video/KSC-20260213-MH-CSH01-0001-CCP_SpaceX_Crew_12_Launch_Clips-M19013/KSC-20260213-MH-CSH01-0001-CCP_SpaceX_Crew_12_Launch_Clips-M19013~mobile.mp4",
            videoDurationLabel: "2:23",
            webURLString: "https://www.reddit.com/r/BeAmazed/",
            likeCount: 11620,
            commentCount: 204,
            repostCount: 0,
            isLiked: false,
            isDownvoted: false,
            isReposted: false,
            isBookmarked: false,
            isRepostItem: false,
            comments: [
                SocialComment(author: "u/pad39a", handle: "u/pad39a", text: "The rumble hits your chest about 15 seconds after liftoff.", relativeTime: "5h", score: 280, depth: 0)
            ]
        )
    ]
}
