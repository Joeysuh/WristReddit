import Foundation

enum APIError: LocalizedError {
    case invalidURL, missingToken, unauthorized, rateLimited, decodingFailed
    case httpStatus(Int, String)

    var errorDescription: String? {
        switch self {
        case .invalidURL: "Invalid feed URL."
        case .missingToken: "Add a Reddit OAuth token or custom feed URL in the WristReddit iPhone app."
        case .unauthorized: "Reddit OAuth token was rejected (401). Check your token in the iPhone app."
        case .rateLimited: "Reddit API rate limit reached (429). Try again shortly."
        case .httpStatus(let code, let detail): "Reddit API error \(code): \(detail)"
        case .decodingFailed: "Could not read Reddit feed response."
        }
    }
}

final class FeedAPIClient {
    private static let excludedHosts: Set<String> = ["reddit.com", "redd.it", "reddituploads.com"]
    private static let imageExtensions = [".jpg", ".jpeg", ".png", ".webp"]
    private static let mediaExtensions = imageExtensions + [".gif", ".mp4"]

    func fetchFeed(channel: FeedChannel, settings: WatchQOLSettings, cursor: String? = nil) async throws -> FeedPage {
        let custom = settings.customFeedURL.trimmed
        if !custom.isEmpty {
            return FeedPage(posts: try await UniversalFeedParser.fetch(urlString: custom), nextCursor: nil)
        }
        let token = settings.apiToken.trimmed
        guard !token.isEmpty else { return FeedPage(posts: AppBrand.previewPosts, nextCursor: nil) }

        let sort = settings.sortOrder.rawValue
        var path = channel.query.lowercased().hasPrefix("r/")
            ? "/\(channel.query)/\(sort).json?limit=25&raw_json=1"
            : "/\(settings.sortOrder == .hot ? "best" : sort).json?limit=25&raw_json=1"
        if settings.sortOrder == .top { path += "&t=day" }
        if let cursor, !cursor.isEmpty {
            path += "&after=\(cursor.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? cursor)"
        }
        guard let url = URL(string: "https://oauth.reddit.com\(path)") else { throw APIError.invalidURL }
        let data = try await send(url: url, method: "GET", token: token)
        return try decodeListing(data)
    }

    func searchPosts(query: String, settings: WatchQOLSettings) async throws -> [SocialPost] {
        let trimmed = query.trimmed
        guard !trimmed.isEmpty else { return [] }
        let custom = settings.customFeedURL.trimmed
        if !custom.isEmpty {
            let needle = trimmed.lowercased()
            return try await UniversalFeedParser.fetch(urlString: custom).filter {
                "\($0.title ?? "") \($0.body) \($0.author) \($0.community ?? "") \($0.flairText ?? "")".lowercased().contains(needle)
            }
        }
        let token = settings.apiToken.trimmed
        guard !token.isEmpty else { return [] }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        guard let url = URL(string: "https://oauth.reddit.com/search.json?q=\(encoded)&limit=20&sort=relevance&raw_json=1") else {
            throw APIError.invalidURL
        }
        let data = try await send(url: url, method: "GET", token: token)
        return try decodeListing(data).posts
    }

    func fetchComments(for post: SocialPost, settings: WatchQOLSettings) async throws -> [SocialComment] {
        guard let token = liveToken(settings, postID: post.id) else { return post.comments }
        let cleanId = post.id.hasPrefix("t3_") ? String(post.id.dropFirst(3)) : post.id
        guard let url = URL(string: "https://oauth.reddit.com/comments/\(cleanId).json?limit=15&depth=3&raw_json=1") else {
            throw APIError.invalidURL
        }
        return parseCommentsJSON(try await send(url: url, method: "GET", token: token))
    }

    func testConnection(settings: WatchQOLSettings) async -> ConnectionTestResult {
        let start = Date()
        let elapsed = { Int(Date().timeIntervalSince(start) * 1000) }
        let custom = settings.customFeedURL.trimmed
        if !custom.isEmpty {
            do {
                let posts = try await UniversalFeedParser.fetch(urlString: custom)
                let ms = elapsed()
                return ConnectionTestResult(ok: true, summary: "Feed OK - \(posts.count) posts (\(ms) ms)", latencyMs: ms)
            } catch {
                return ConnectionTestResult(ok: false, summary: error.localizedDescription, latencyMs: elapsed())
            }
        }
        let token = settings.apiToken.trimmed
        guard !token.isEmpty else {
            return ConnectionTestResult(ok: false, summary: "Enter a Reddit OAuth token or RSS / Atom / JSON Feed URL first.", latencyMs: 0)
        }
        do {
            guard let url = URL(string: "https://oauth.reddit.com/api/v1/me") else { throw APIError.invalidURL }
            let data = try await send(url: url, method: "GET", token: token)
            let me = try JSONDecoder().decode(RedditMeResponse.self, from: data)
            let ms = elapsed()
            return ConnectionTestResult(ok: true, summary: "Connected as \(me.name.map { "u/\($0)" } ?? "Reddit user") (\(ms) ms)", latencyMs: ms)
        } catch {
            return ConnectionTestResult(ok: false, summary: error.localizedDescription, latencyMs: elapsed())
        }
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
        guard let token = liveToken(settings, postID: post.id),
              let url = URL(string: nowBookmarked ? "https://oauth.reddit.com/api/save" : "https://oauth.reddit.com/api/unsave") else { return }
        _ = try await send(url: url, method: "POST", token: token, formBody: ["id": post.id])
    }

    func sendReply(to post: SocialPost, text: String, settings: WatchQOLSettings) async throws {
        guard let token = liveToken(settings, postID: post.id),
              let url = URL(string: "https://oauth.reddit.com/api/comment") else { return }
        _ = try await send(url: url, method: "POST", token: token, formBody: ["thing_id": post.id, "text": text, "api_type": "json"])
    }

    func createPost(text: String, destination: String, settings: WatchQOLSettings) async throws {
        let token = settings.apiToken.trimmed
        guard !token.isEmpty, let url = URL(string: "https://oauth.reddit.com/api/submit") else { return }
        var sub = destination.trimmed
        if sub.lowercased().hasPrefix("r/") { sub = String(sub.dropFirst(2)) }
        _ = try await send(url: url, method: "POST", token: token, formBody: ["sr": sub.isEmpty ? "test" : sub, "kind": "self", "title": text, "text": "", "api_type": "json"])
    }

    // MARK: - Helpers

    private func liveToken(_ settings: WatchQOLSettings, postID: String) -> String? {
        let token = settings.apiToken.trimmed
        guard !token.isEmpty, !postID.hasPrefix("t3_wr_preview"), !postID.hasPrefix("t3_local") else { return nil }
        return token
    }

    private func sendVote(postID: String, dir: Int, settings: WatchQOLSettings) async throws {
        guard let token = liveToken(settings, postID: postID),
              let url = URL(string: "https://oauth.reddit.com/api/vote") else { return }
        _ = try await send(url: url, method: "POST", token: token, formBody: ["id": postID, "dir": "\(dir)"])
    }

    private func send(url: URL, method: String, token: String, formBody: [String: String]? = nil) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 18
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("watchOS:com.wristreddit.app:v4.0.0", forHTTPHeaderField: "User-Agent")
        if let formBody {
            var comps = URLComponents()
            comps.queryItems = formBody.map { URLQueryItem(name: $0.key, value: $0.value) }
            req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 { throw APIError.unauthorized }
            if http.statusCode == 429 { throw APIError.rateLimited }
            if !(200...299).contains(http.statusCode) {
                throw APIError.httpStatus(http.statusCode, String(data: data.prefix(140), encoding: .utf8) ?? "Request failed")
            }
        }
        return data
    }

    private func decodeListing(_ data: Data) throws -> FeedPage {
        let listing = try JSONDecoder().decode(RedditListingResponse.self, from: data)
        let posts = listing.data.children.map { child -> SocialPost in
            let d = child.data
            let sub = d.subreddit_name_prefixed ?? "r/reddit"
            let media = d.crosspost_parent_list?.first ?? d
            let galleryURLs = Self.extractGalleryURLs(from: media)
            let directImage = galleryURLs.first ?? Self.extractImageURL(from: media)
            let externalLink = Self.extractExternalLink(from: media)
            let flair = d.link_flair_text?.unescapingHTMLEntities.trimmed

            return SocialPost(
                id: d.name ?? "t3_\(d.id)",
                author: "u/\(d.author ?? "redditor")",
                handle: sub,
                avatarInitials: UniversalFeedParser.initials(from: sub),
                avatarColorHex: "ff4500",
                community: sub,
                relativeTime: UniversalFeedParser.relativeTime(utc: d.created_utc),
                title: d.title?.unescapingHTMLEntities,
                body: (d.selftext ?? "").unescapingHTMLEntities,
                imageURLString: directImage,
                mediaGalleryURLStrings: galleryURLs,
                videoURLString: media.secure_media?.reddit_video?.fallback_url?.unescapingHTMLEntities,
                videoDurationLabel: media.secure_media?.reddit_video?.duration.map { UniversalFeedParser.formatDuration(seconds: $0) },
                externalLinkURLString: externalLink?.url,
                externalLinkDomain: externalLink?.domain,
                flairText: flair?.isEmpty == false ? flair : nil,
                isSpoiler: (d.spoiler ?? false) || (media.spoiler ?? false),
                isNSFW: (d.over_18 ?? false) || (media.over_18 ?? false),
                isPinned: d.stickied ?? false,
                webURLString: d.permalink.map { "https://www.reddit.com\($0)" } ?? "https://www.reddit.com/",
                likeCount: d.score ?? 0,
                commentCount: d.num_comments ?? 0,
                isLiked: d.likes == true,
                isDownvoted: d.likes == false,
                isBookmarked: d.saved ?? false
            )
        }
        return FeedPage(posts: posts, nextCursor: listing.data.after)
    }

    private static func extractGalleryURLs(from d: RedditListingResponse.PostData) -> [String] {
        guard let items = d.gallery_data?.items, let metadata = d.media_metadata else { return [] }
        var seen = Set<String>()
        return items.compactMap { item in
            guard let raw = metadata[item.media_id]?.p?.last?.u ?? metadata[item.media_id]?.s?.u else { return nil }
            let cleaned = raw.unescapingHTMLEntities.trimmed
            return (!cleaned.isEmpty && seen.insert(cleaned).inserted) ? cleaned : nil
        }
    }

    private static func extractImageURL(from d: RedditListingResponse.PostData) -> String? {
        if let url = d.url_overridden_by_dest, imageExtensions.contains(where: { url.lowercased().hasSuffix($0) }) {
            return url.unescapingHTMLEntities
        }
        return d.preview?.images?.first?.source?.url?.unescapingHTMLEntities
    }

    private static func extractExternalLink(from d: RedditListingResponse.PostData) -> (url: String, domain: String)? {
        guard d.is_self != true,
              let raw = d.url_overridden_by_dest?.unescapingHTMLEntities.trimmed, !raw.isEmpty,
              let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = UniversalFeedParser.cleanDomain(from: url),
              !excludedHosts.contains(host),
              !excludedHosts.contains(where: { host.hasSuffix(".\($0)") }),
              !mediaExtensions.contains(where: { url.path.lowercased().hasSuffix($0) }) else { return nil }
        return (raw, host)
    }

    private func parseCommentsJSON(_ data: Data) -> [SocialComment] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]], root.count >= 2,
              let children = (root[1]["data"] as? [String: Any])?["children"] as? [[String: Any]] else { return [] }
        var result: [SocialComment] = []
        func collect(_ items: [[String: Any]], depth: Int) {
            for item in items where result.count < 24 {
                guard (item["kind"] as? String) == "t1",
                      let c = item["data"] as? [String: Any],
                      let body = c["body"] as? String, body != "[deleted]", body != "[removed]" else { continue }
                let author = (c["author"] as? String) ?? "redditor"
                result.append(SocialComment(
                    id: (c["name"] as? String) ?? (c["id"] as? String) ?? UUID().uuidString,
                    author: "u/\(author)",
                    handle: "u/\(author)",
                    text: body.unescapingHTMLEntities,
                    relativeTime: UniversalFeedParser.relativeTime(utc: c["created_utc"] as? Double),
                    score: (c["score"] as? Int) ?? 0,
                    depth: min(depth, 2)
                ))
                if depth < 2,
                   let rChildren = ((c["replies"] as? [String: Any])?["data"] as? [String: Any])?["children"] as? [[String: Any]] {
                    collect(rChildren, depth: depth + 1)
                }
            }
        }
        collect(children, depth: 0)
        return result
    }
}

private struct RedditMeResponse: Decodable { let name: String? }

private struct RedditListingResponse: Decodable {
    struct PostData: Decodable {
        struct Preview: Decodable {
            struct ImageItem: Decodable { struct Source: Decodable { let url: String? }; let source: Source? }
            let images: [ImageItem]?
        }
        struct SecureMedia: Decodable {
            struct RedditVideo: Decodable { let fallback_url: String?; let duration: Int? }
            let reddit_video: RedditVideo?
        }
        struct GalleryData: Decodable { struct Item: Decodable { let media_id: String }; let items: [Item]? }
        struct MediaMeta: Decodable { struct Img: Decodable { let u: String? }; let s: Img?; let p: [Img]? }
        let id: String
        let name, title, selftext, author, subreddit_name_prefixed, permalink, url_overridden_by_dest, link_flair_text: String?
        let created_utc: Double?
        let score, num_comments: Int?
        let likes, saved, spoiler, over_18, stickied, is_self: Bool?
        let preview: Preview?
        let secure_media: SecureMedia?
        let gallery_data: GalleryData?
        let media_metadata: [String: MediaMeta]?
        let crosspost_parent_list: [PostData]?
    }
    struct ListingData: Decodable {
        struct Child: Decodable { let data: PostData }
        let after: String?
        let children: [Child]
    }
    let data: ListingData
}
