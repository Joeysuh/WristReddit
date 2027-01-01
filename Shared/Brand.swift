import Foundation
import SwiftUI

enum AppBrand {
    static let appName = "WristReddit"
    static let platformName = "Reddit"
    static let storagePrefix = "wristreddit.v2"
    static let callbackScheme = "wristreddit"
    static let primaryWebURLString = "https://www.reddit.com/"
    static let loginWebURLString = "https://www.reddit.com/login/"
    static let composeBlankURLString = "https://www.reddit.com/submit"
    static let accentColor = Color(red: 1.0, green: 0.27, blue: 0.0)
    static let inputPlaceholder = "r/subreddit"
    static let inputHint = "e.g. r/applewatch, r/pics, r/BeAmazed"
    static let apiTokenTitle = "Reddit OAuth Token (Optional)"
    static let apiTokenPlaceholder = "Paste Reddit OAuth Bearer token"
    static let apiSetupHint = "100% free via Live Web mode or any free RSS, Atom, or JSON Feed URL. Optional Reddit OAuth token enables direct native reads and writes for this account."

    static var defaultAccounts: [AccountProfile] {
        [
            AccountProfile(label: "Main", handle: "u/main", colorHex: "ff4500", ephemeralWebSession: false),
            AccountProfile(label: "Alt", handle: "u/alt", colorHex: "a855f7", ephemeralWebSession: true),
            AccountProfile(label: "Guest", handle: "Private", colorHex: "64748b", ephemeralWebSession: true)
        ]
    }

    static func searchWebURL(query: String) -> URL? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return URL(string: "https://www.reddit.com/search/") }
        var comps = URLComponents(string: "https://www.reddit.com/search/")
        comps?.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        return comps?.url
    }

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
            author: "u/solar_watch",
            handle: "r/space",
            isVerified: false,
            avatarInitials: "SP",
            avatarColorHex: "dc2626",
            community: "r/space",
            relativeTime: "3h",
            title: "M-class solar flare erupting off the Sun's limb captured by NASA SDO",
            body: "Extreme ultraviolet footage from the Solar Dynamics Observatory showing plasma loops arching thousands of miles above the surface.",
            imageURLString: "https://images-assets.nasa.gov/video/GSFC_20160426_SDO_m12224_SolarFlare/GSFC_20160426_SDO_m12224_SolarFlare~thumb.jpg",
            videoURLString: "https://images-assets.nasa.gov/video/GSFC_20160426_SDO_m12224_SolarFlare/GSFC_20160426_SDO_m12224_SolarFlare~mobile.mp4",
            videoDurationLabel: "1:19",
            flairText: "Video",
            webURLString: "https://www.reddit.com/r/space/",
            likeCount: 24810,
            commentCount: 742,
            repostCount: 0,
            isLiked: false,
            isDownvoted: false,
            isReposted: false,
            isBookmarked: false,
            isRepostItem: false,
            comments: [
                SocialComment(id: "wr-c1-1", author: "u/astro_nerds", handle: "u/astro_nerds", text: "That coronal loop is several Earths tall — looks incredible on OLED.", relativeTime: "2h", score: 1840, depth: 0),
                SocialComment(id: "wr-c1-2", author: "u/northern_sky", handle: "u/northern_sky", text: "Fingers crossed for strong aurora activity across Canada this week.", relativeTime: "1h", score: 612, depth: 1)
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
            title: "Two glacier lakes in one morning across Banff National Park [OC]",
            body: "Started at 4:45 AM for mirror-still water at Moraine Lake before driving north up the Icefields Parkway to overlook Peyto Lake. Swipe to view both frames.",
            imageURLString: "https://upload.wikimedia.org/wikipedia/commons/thumb/c/c5/Moraine_Lake_17092005.jpg/960px-Moraine_Lake_17092005.jpg",
            mediaGalleryURLStrings: [
                "https://upload.wikimedia.org/wikipedia/commons/thumb/c/c5/Moraine_Lake_17092005.jpg/960px-Moraine_Lake_17092005.jpg",
                "https://upload.wikimedia.org/wikipedia/commons/thumb/9/91/Peyto_Lake-Banff_NP-Canada.jpg/960px-Peyto_Lake-Banff_NP-Canada.jpg"
            ],
            videoURLString: nil,
            videoDurationLabel: nil,
            flairText: "OC Gallery",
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
                SocialComment(id: "wr-c2-1", author: "u/rockies_hiker", handle: "u/rockies_hiker", text: "That glacial turquoise color at both Moraine and Peyto never looks real until you see it yourself.", relativeTime: "4h", score: 490, depth: 0)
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
            imageURLString: "https://images-assets.nasa.gov/video/KSC-20260213-MH-CSH01-0001-CCP_SpaceX_Crew_12_Launch_Clips-M19013/KSC-20260213-MH-CSH01-0001-CCP_SpaceX_Crew_12_Launch_Clips-M19013~thumb.jpg",
            videoURLString: "https://images-assets.nasa.gov/video/KSC-20260213-MH-CSH01-0001-CCP_SpaceX_Crew_12_Launch_Clips-M19013/KSC-20260213-MH-CSH01-0001-CCP_SpaceX_Crew_12_Launch_Clips-M19013~mobile.mp4",
            videoDurationLabel: "2:23",
            flairText: "Space",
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
                SocialComment(id: "wr-c3-1", author: "u/pad39a", handle: "u/pad39a", text: "The rumble hits your chest about 15 seconds after liftoff.", relativeTime: "5h", score: 280, depth: 0)
            ]
        ),
        SocialPost(
            id: "t3_wr_preview_4",
            author: "u/orbital_reader",
            handle: "r/scifi",
            isVerified: false,
            avatarInitials: "SF",
            avatarColorHex: "7c3aed",
            community: "r/scifi",
            relativeTime: "9h",
            title: "Final chapter breakdown: why the orbital relay twist rewrites the whole trilogy",
            body: "Major ending spoiler ahead. The distress beacon repeating from Europa was not transmitted by the first survey crew — it was echoed back from the station's own drift log seven years prior, which is why every timestamp lagged by exactly 41 minutes.",
            imageURLString: nil,
            videoURLString: nil,
            videoDurationLabel: nil,
            flairText: "Spoiler",
            isSpoiler: true,
            webURLString: "https://www.reddit.com/r/scifi/",
            likeCount: 6420,
            commentCount: 486,
            repostCount: 0,
            isLiked: false,
            isDownvoted: false,
            isReposted: false,
            isBookmarked: false,
            isRepostItem: false,
            comments: [
                SocialComment(id: "wr-c4-1", author: "u/kepler_fan", handle: "u/kepler_fan", text: "That explains why the flight recorder checksum matched chapter one line for line. Incredible setup.", relativeTime: "8h", score: 940, depth: 0),
                SocialComment(id: "wr-c4-2", author: "u/orbital_reader", handle: "u/orbital_reader", text: "Yes! If you re-read the airlock log in book one, the 41-minute drift is already printed in the header.", relativeTime: "7h", score: 512, depth: 1),
                SocialComment(id: "wr-c4-3", author: "u/deep_archive", handle: "u/deep_archive", text: "Just flipped back to page 44 and confirmed it. No wonder the author kept mentioning clock sync.", relativeTime: "5h", score: 238, depth: 2),
                SocialComment(id: "wr-c4-4", author: "u/midnight_tea", handle: "u/midnight_tea", text: "Best trilogy payoff I have read in years. Listening to this thread with Read Aloud on the walk home.", relativeTime: "3h", score: 124, depth: 0)
            ]
        ),
        SocialPost(
            id: "t3_wr_preview_5",
            author: "u/astro_brief",
            handle: "r/science",
            isVerified: false,
            avatarInitials: "SC",
            avatarColorHex: "0284c7",
            community: "r/science",
            relativeTime: "11h",
            title: "NASA Artemis Architecture: Sustaining Deep-Space Exploration Around the Moon",
            body: "Overview of the lunar south pole landing sites, Gateway orbital outpost logistics, and long-duration radiation shielding milestones.",
            imageURLString: "https://images-assets.nasa.gov/image/PIA23645/PIA23645~small.jpg",
            videoURLString: nil,
            videoDurationLabel: nil,
            externalLinkURLString: "https://www.nasa.gov/humans-in-space/artemis/",
            externalLinkDomain: "nasa.gov",
            flairText: "Deep Dive",
            webURLString: "https://www.reddit.com/r/science/",
            likeCount: 9380,
            commentCount: 271,
            repostCount: 0,
            isLiked: false,
            isDownvoted: false,
            isReposted: false,
            isBookmarked: false,
            isRepostItem: false,
            comments: [
                SocialComment(id: "wr-c5-1", author: "u/lunar_orbit", handle: "u/lunar_orbit", text: "The permanently shadowed craters near the lunar south pole are the biggest prize for in-situ water ice.", relativeTime: "9h", score: 318, depth: 0)
            ]
        )
    ]
}
