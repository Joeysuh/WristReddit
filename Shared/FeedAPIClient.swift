import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case missingToken
    case unauthorized
    case httpStatus(Int, String)
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid feed URL."
        case .missingToken: return "Add a Reddit OAuth token or custom feed URL in the WristReddit iPhone app."
        case .unauthorized: return "Reddit OAuth token was rejected (401). Check your token in the iPhone app."
        case .httpStatus(let code, let detail): return "Reddit API error \(code): \(detail)"
        case .decodingFailed: return "Could not read Reddit feed response."
        }
    }
}

final class FeedAPIClient {
    func fetchFeed(channel: FeedChannel, settings: WatchQOLSettings) async throws -> [SocialPost] {
        let custom = settings.customFeedURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            return try await fetchCustomJSON(urlString: custom)
        }

        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            return AppBrand.previewPosts
        }

        let path: String
        if channel.query.lowercased().hasPrefix("r/") {
            path = "/\(channel.query)/hot.json?limit=25&raw_json=1"
        } else {
            path = "/best.json?limit=25&raw_json=1"
        }

        guard let url = URL(string: "https://oauth.reddit.com\(path)") else { throw APIError.invalidURL }
        let data = try await sendRequest(url: url, method: "GET", token: token, formBody: nil)
        return try decodeRedditListing(data)
    }

    func toggleLike(post: SocialPost, nowLiked: Bool, settings: WatchQOLSettings) async throws {
        try await sendVote(postID: post.id, dir: nowLiked ? 1 : 0, settings: settings)
    }

    func toggleDownvote(post: SocialPost, nowDownvoted: Bool, settings: WatchQOLSettings) async throws {
        try await sendVote(postID: post.id, dir: nowDownvoted ? -1 : 0, settings: settings)
    }

    func toggleRepost(post: SocialPost, nowReposted: Bool, settings: WatchQOLSettings) async throws {
        // Reddit uses Upvote/Save rather than Repost
    }

    func toggleBookmark(post: SocialPost, nowBookmarked: Bool, settings: WatchQOLSettings) async throws {
        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return }
        let endpoint = nowBookmarked ? "https://oauth.reddit.com/api/save" : "https://oauth.reddit.com/api/unsave"
        guard let url = URL(string: endpoint) else { throw APIError.invalidURL }
        _ = try await sendRequest(url: url, method: "POST", token: token, formBody: ["id": post.id])
    }

    func sendReply(to post: SocialPost, text: String, settings: WatchQOLSettings) async throws {
        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return }
        guard let url = URL(string: "https://oauth.reddit.com/api/comment") else { throw APIError.invalidURL }
        _ = try await sendRequest(
            url: url,
            method: "POST",
            token: token,
            formBody: ["thing_id": post.id, "text": text, "api_type": "json"]
        )
    }

    func createPost(text: String, destination: String, settings: WatchQOLSettings) async throws {
        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return }
        guard let url = URL(string: "https://oauth.reddit.com/api/submit") else { throw APIError.invalidURL }
        var sub = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        if sub.lowercased().hasPrefix("r/") { sub = String(sub.dropFirst(2)) }
        if sub.isEmpty { sub = "test" }
        _ = try await sendRequest(
            url: url,
            method: "POST",
            token: token,
            formBody: ["sr": sub, "kind": "self", "title": text, "text": "", "api_type": "json"]
        )
    }

    // MARK: - Private helpers

    private func sendVote(postID: String, dir: Int, settings: WatchQOLSettings) async throws {
        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return }
        guard let url = URL(string: "https://oauth.reddit.com/api/vote") else { throw APIError.invalidURL }
        _ = try await sendRequest(url: url, method: "POST", token: token, formBody: ["id": postID, "dir": "\(dir)"])
    }

    private func fetchCustomJSON(urlString: String) async throws -> [SocialPost] {
        guard let url = URL(string: urlString) else { throw APIError.invalidURL }
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw APIError.httpStatus(http.statusCode, "Custom feed failed")
        }
        return try JSONDecoder().decode([SocialPost].self, from: data)
    }

    private func sendRequest(url: URL, method: String, token: String, formBody: [String: String]?) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 18
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("watchOS:com.wristreddit.app:v2.0.0", forHTTPHeaderField: "User-Agent")
        if let formBody {
            var comps = URLComponents()
            comps.queryItems = formBody.map { URLQueryItem(name: $0.key, value: $0.value) }
            req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 { throw APIError.unauthorized }
            if !(200...299).contains(http.statusCode) {
                let snippet = String(data: data.prefix(140), encoding: .utf8) ?? "Request failed"
                throw APIError.httpStatus(http.statusCode, snippet)
            }
        }
        return data
    }

    private func decodeRedditListing(_ data: Data) throws -> [SocialPost] {
        let listing = try JSONDecoder().decode(RedditListingResponse.self, from: data)
        return listing.data.children.map { child in
            let d = child.data
            let sub = d.subreddit_name_prefixed ?? "r/reddit"
            let cleanInitials = String(sub.replacingOccurrences(of: "r/", with: "").prefix(2)).uppercased()
            let directImage: String?
            if let url = d.url_overridden_by_dest,
               (url.hasSuffix(".jpg") || url.hasSuffix(".jpeg") || url.hasSuffix(".png") || url.hasSuffix(".webp")) {
                directImage = url
            } else {
                directImage = d.preview?.images?.first?.source?.url
            }
            let videoURL = d.secure_media?.reddit_video?.fallback_url
            let durationLabel = d.secure_media?.reddit_video?.duration.map { sec in
                String(format: "%d:%02d", sec / 60, sec % 60)
            }
            let permalink = d.permalink.map { "https://www.reddit.com\($0)" } ?? "https://www.reddit.com/"

            return SocialPost(
                id: d.name ?? "t3_\(d.id)",
                author: "u/\(d.author ?? "redditor")",
                handle: sub,
                isVerified: false,
                avatarInitials: cleanInitials.isEmpty ? "R" : cleanInitials,
                avatarColorHex: "ff4500",
                community: sub,
                relativeTime: Self.relativeTime(utc: d.created_utc),
                title: d.title,
                body: d.selftext ?? "",
                imageURLString: directImage,
                videoURLString: videoURL,
                videoDurationLabel: durationLabel,
                webURLString: permalink,
                likeCount: d.score ?? 0,
                commentCount: d.num_comments ?? 0,
                repostCount: 0,
                isLiked: d.likes == true,
                isDownvoted: d.likes == false,
                isReposted: false,
                isBookmarked: d.saved ?? false,
                isRepostItem: false,
                comments: []
            )
        }
    }

    private static func relativeTime(utc: Double?) -> String {
        guard let utc else { return "now" }
        let diff = max(0, Int(Date().timeIntervalSince1970 - utc))
        if diff < 60 { return "\(diff)s" }
        if diff < 3600 { return "\(diff / 60)m" }
        if diff < 86400 { return "\(diff / 3600)h" }
        return "\(diff / 86400)d"
    }
}

private struct RedditListingResponse: Decodable {
    struct ListingData: Decodable {
        struct Child: Decodable {
            struct PostData: Decodable {
                struct Preview: Decodable {
                    struct ImageItem: Decodable {
                        struct Source: Decodable { let url: String? }
                        let source: Source?
                    }
                    let images: [ImageItem]?
                }
                struct SecureMedia: Decodable {
                    struct RedditVideo: Decodable {
                        let fallback_url: String?
                        let duration: Int?
                    }
                    let reddit_video: RedditVideo?
                }
                let id: String
                let name: String?
                let title: String?
                let selftext: String?
                let author: String?
                let subreddit_name_prefixed: String?
                let created_utc: Double?
                let score: Int?
                let num_comments: Int?
                let likes: Bool?
                let saved: Bool?
                let permalink: String?
                let url_overridden_by_dest: String?
                let preview: Preview?
                let secure_media: SecureMedia?
            }
            let data: PostData
        }
        let children: [Child]
    }
    let data: ListingData
}
