import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case missingToken
    case unauthorized
    case rateLimited
    case httpStatus(Int, String)
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid feed URL."
        case .missingToken: return "Add a Reddit OAuth token or custom feed URL in the WristReddit iPhone app."
        case .unauthorized: return "Reddit OAuth token was rejected (401). Check your token in the iPhone app."
        case .rateLimited: return "Reddit API rate limit reached (429). Try again shortly."
        case .httpStatus(let code, let detail): return "Reddit API error \(code): \(detail)"
        case .decodingFailed: return "Could not read Reddit feed response."
        }
    }
}

final class FeedAPIClient {
    func fetchFeed(channel: FeedChannel, settings: WatchQOLSettings, cursor: String? = nil) async throws -> FeedPage {
        let custom = settings.customFeedURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            let posts = try await fetchCustomJSON(urlString: custom)
            return FeedPage(posts: posts, nextCursor: nil)
        }

        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            return FeedPage(posts: AppBrand.previewPosts, nextCursor: nil)
        }

        let sort = settings.sortOrder.rawValue
        var path: String
        if channel.query.lowercased().hasPrefix("r/") {
            path = "/\(channel.query)/\(sort).json?limit=25&raw_json=1"
        } else {
            let homeSort = settings.sortOrder == .hot ? "best" : sort
            path = "/\(homeSort).json?limit=25&raw_json=1"
        }
        if settings.sortOrder == .top {
            path += "&t=day"
        }
        if let cursor, !cursor.isEmpty {
            let encoded = cursor.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? cursor
            path += "&after=\(encoded)"
        }

        guard let url = URL(string: "https://oauth.reddit.com\(path)") else { throw APIError.invalidURL }
        let data = try await sendRequest(url: url, method: "GET", token: token, formBody: nil)
        return try decodeRedditListing(data)
    }

    func searchPosts(query: String, settings: WatchQOLSettings) async throws -> [SocialPost] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let custom = settings.customFeedURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            let all = try await fetchCustomJSON(urlString: custom)
            let needle = trimmed.lowercased()
            return all.filter {
                "\($0.title ?? "") \($0.body) \($0.author) \($0.community ?? "")".lowercased().contains(needle)
            }
        }
        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return [] }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        guard let url = URL(string: "https://oauth.reddit.com/search.json?q=\(encoded)&limit=20&sort=relevance&raw_json=1") else {
            throw APIError.invalidURL
        }
        let data = try await sendRequest(url: url, method: "GET", token: token, formBody: nil)
        return try decodeRedditListing(data).posts
    }

    func fetchComments(for post: SocialPost, settings: WatchQOLSettings) async throws -> [SocialComment] {
        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty, !post.id.hasPrefix("t3_wr_preview"), !post.id.hasPrefix("t3_local") else {
            return post.comments
        }
        let cleanId = post.id.hasPrefix("t3_") ? String(post.id.dropFirst(3)) : post.id
        guard let url = URL(string: "https://oauth.reddit.com/comments/\(cleanId).json?limit=15&depth=3&raw_json=1") else {
            throw APIError.invalidURL
        }
        let data = try await sendRequest(url: url, method: "GET", token: token, formBody: nil)
        return parseCommentsJSON(data)
    }

    func testConnection(settings: WatchQOLSettings) async -> ConnectionTestResult {
        let start = Date()
        let custom = settings.customFeedURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            do {
                let posts = try await fetchCustomJSON(urlString: custom)
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                return ConnectionTestResult(ok: true, summary: "Feed OK - \(posts.count) posts (\(ms) ms)", latencyMs: ms)
            } catch {
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                return ConnectionTestResult(ok: false, summary: error.localizedDescription, latencyMs: ms)
            }
        }

        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            return ConnectionTestResult(ok: false, summary: "Enter a Reddit OAuth token or RSS / Atom / JSON Feed URL first.", latencyMs: 0)
        }

        do {
            guard let url = URL(string: "https://oauth.reddit.com/api/v1/me") else { throw APIError.invalidURL }
            let data = try await sendRequest(url: url, method: "GET", token: token, formBody: nil)
            let me = try JSONDecoder().decode(RedditMeResponse.self, from: data)
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            let user = me.name.map { "u/\($0)" } ?? "Reddit user"
            return ConnectionTestResult(ok: true, summary: "Connected as \(user) (\(ms) ms)", latencyMs: ms)
        } catch {
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            return ConnectionTestResult(ok: false, summary: error.localizedDescription, latencyMs: ms)
        }
    }

    func toggleLike(post: SocialPost, nowLiked: Bool, settings: WatchQOLSettings) async throws {
        guard !post.id.hasPrefix("t3_wr_preview"), !post.id.hasPrefix("t3_local") else { return }
        try await sendVote(postID: post.id, dir: nowLiked ? 1 : 0, settings: settings)
    }

    func toggleDownvote(post: SocialPost, nowDownvoted: Bool, settings: WatchQOLSettings) async throws {
        guard !post.id.hasPrefix("t3_wr_preview"), !post.id.hasPrefix("t3_local") else { return }
        try await sendVote(postID: post.id, dir: nowDownvoted ? -1 : 0, settings: settings)
    }

    func toggleRepost(post: SocialPost, nowReposted: Bool, settings: WatchQOLSettings) async throws {
        // Reddit uses Upvote/Save rather than Repost
    }

    func toggleBookmark(post: SocialPost, nowBookmarked: Bool, settings: WatchQOLSettings) async throws {
        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty, !post.id.hasPrefix("t3_wr_preview"), !post.id.hasPrefix("t3_local") else { return }
        let endpoint = nowBookmarked ? "https://oauth.reddit.com/api/save" : "https://oauth.reddit.com/api/unsave"
        guard let url = URL(string: endpoint) else { throw APIError.invalidURL }
        _ = try await sendRequest(url: url, method: "POST", token: token, formBody: ["id": post.id])
    }

    func sendReply(to post: SocialPost, text: String, settings: WatchQOLSettings) async throws {
        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty, !post.id.hasPrefix("t3_wr_preview"), !post.id.hasPrefix("t3_local") else { return }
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
        var req = URLRequest(url: url)
        req.timeoutInterval = 18
        req.setValue("application/rss+xml, application/atom+xml, application/feed+json, application/json, application/xml, text/xml, */*", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw APIError.httpStatus(http.statusCode, "Custom feed failed")
        }
        return try UniversalFeedParser.parse(data: data, sourceURL: url)
    }

    private func sendRequest(url: URL, method: String, token: String, formBody: [String: String]?) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 18
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("watchOS:com.wristreddit.app:v3.0.0", forHTTPHeaderField: "User-Agent")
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
                let snippet = String(data: data.prefix(140), encoding: .utf8) ?? "Request failed"
                throw APIError.httpStatus(http.statusCode, snippet)
            }
        }
        return data
    }

    private func decodeRedditListing(_ data: Data) throws -> FeedPage {
        let listing = try JSONDecoder().decode(RedditListingResponse.self, from: data)
        let posts: [SocialPost] = listing.data.children.map { child in
            let d = child.data
            let sub = d.subreddit_name_prefixed ?? "r/reddit"
            let cleanInitials = String(sub.replacingOccurrences(of: "r/", with: "").prefix(2)).uppercased()
            let mediaSource = d.crosspost_parent_list?.first ?? d

            let galleryURLs = Self.extractGalleryImageURLs(from: mediaSource)
            let directImage = galleryURLs.first ?? Self.extractImageURL(from: mediaSource)
            let videoURL = mediaSource.secure_media?.reddit_video?.fallback_url?.unescapingHTMLEntities
            let durationLabel = mediaSource.secure_media?.reddit_video?.duration.map { sec in
                String(format: "%d:%02d", sec / 60, sec % 60)
            }
            let externalLink = Self.extractExternalLink(from: mediaSource)
            let rawFlair = d.link_flair_text?.unescapingHTMLEntities.trimmingCharacters(in: .whitespacesAndNewlines)
            let flairText = (rawFlair?.isEmpty == false) ? rawFlair : nil
            let isSpoiler = (d.spoiler ?? false) || (mediaSource.spoiler ?? false)
            let isNSFW = (d.over_18 ?? false) || (mediaSource.over_18 ?? false)
            let isPinned = d.stickied ?? false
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
                title: d.title?.unescapingHTMLEntities,
                body: (d.selftext ?? "").unescapingHTMLEntities,
                imageURLString: directImage,
                mediaGalleryURLStrings: galleryURLs,
                videoURLString: videoURL,
                videoDurationLabel: durationLabel,
                externalLinkURLString: externalLink?.url,
                externalLinkDomain: externalLink?.domain,
                flairText: flairText,
                isSpoiler: isSpoiler,
                isNSFW: isNSFW,
                isPinned: isPinned,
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
        return FeedPage(posts: posts, nextCursor: listing.data.after)
    }

    private static func extractGalleryImageURLs(from d: RedditListingResponse.ListingData.Child.PostData) -> [String] {
        guard let items = d.gallery_data?.items, !items.isEmpty,
              let metadata = d.media_metadata else {
            return []
        }
        var urls: [String] = []
        var seen = Set<String>()
        for item in items {
            guard let meta = metadata[item.media_id],
                  let raw = meta.p?.last?.u ?? meta.s?.u else {
                continue
            }
            let cleaned = raw.unescapingHTMLEntities.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty && seen.insert(cleaned).inserted {
                urls.append(cleaned)
            }
        }
        return urls
    }

    private static func extractImageURL(from d: RedditListingResponse.ListingData.Child.PostData) -> String? {
        if let url = d.url_overridden_by_dest {
            let lower = url.lowercased()
            if lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") || lower.hasSuffix(".png") || lower.hasSuffix(".webp") {
                return url.unescapingHTMLEntities
            }
        }
        if let firstGalleryID = d.gallery_data?.items?.first?.media_id,
           let meta = d.media_metadata?[firstGalleryID] {
            if let best = meta.p?.last?.u ?? meta.s?.u {
                return best.unescapingHTMLEntities
            }
        }
        if let preview = d.preview?.images?.first?.source?.url {
            return preview.unescapingHTMLEntities
        }
        return nil
    }

    private static func extractExternalLink(from d: RedditListingResponse.ListingData.Child.PostData) -> (url: String, domain: String)? {
        guard d.is_self != true,
              let raw = d.url_overridden_by_dest?.unescapingHTMLEntities.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let rawHost = url.host?.lowercased() else {
            return nil
        }
        let bareHost = rawHost.replacingOccurrences(of: "www.", with: "")
        if bareHost == "reddit.com" || bareHost.hasSuffix(".reddit.com") ||
           bareHost == "redd.it" || bareHost.hasSuffix(".redd.it") ||
           bareHost == "reddituploads.com" || bareHost.hasSuffix(".reddituploads.com") {
            return nil
        }
        let lowerPath = url.path.lowercased()
        if lowerPath.hasSuffix(".jpg") || lowerPath.hasSuffix(".jpeg") ||
           lowerPath.hasSuffix(".png") || lowerPath.hasSuffix(".webp") ||
           lowerPath.hasSuffix(".gif") || lowerPath.hasSuffix(".mp4") {
            return nil
        }
        return (raw, bareHost)
    }

    private func parseCommentsJSON(_ data: Data) -> [SocialComment] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              root.count >= 2,
              let commentListing = root[1]["data"] as? [String: Any],
              let children = commentListing["children"] as? [[String: Any]] else {
            return []
        }

        var result: [SocialComment] = []
        func collect(_ items: [[String: Any]], depth: Int) {
            for item in items {
                guard result.count < 24 else { return }
                guard (item["kind"] as? String) == "t1",
                      let cData = item["data"] as? [String: Any],
                      let body = cData["body"] as? String,
                      body != "[deleted]", body != "[removed]" else {
                    continue
                }
                let id = (cData["name"] as? String) ?? (cData["id"] as? String) ?? UUID().uuidString
                let author = (cData["author"] as? String) ?? "redditor"
                let score = (cData["score"] as? Int) ?? 0
                let utc = cData["created_utc"] as? Double
                result.append(
                    SocialComment(
                        id: id,
                        author: "u/\(author)",
                        handle: "u/\(author)",
                        text: body.unescapingHTMLEntities,
                        relativeTime: Self.relativeTime(utc: utc),
                        score: score,
                        depth: min(depth, 2)
                    )
                )
                if depth < 2,
                   let replies = cData["replies"] as? [String: Any],
                   let rData = replies["data"] as? [String: Any],
                   let rChildren = rData["children"] as? [[String: Any]] {
                    collect(rChildren, depth: depth + 1)
                }
            }
        }

        collect(children, depth: 0)
        return result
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

private struct RedditMeResponse: Decodable {
    let name: String?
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
                struct GalleryData: Decodable {
                    struct Item: Decodable { let media_id: String }
                    let items: [Item]?
                }
                struct MediaMeta: Decodable {
                    struct Img: Decodable { let u: String? }
                    let s: Img?
                    let p: [Img]?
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
                let link_flair_text: String?
                let spoiler: Bool?
                let over_18: Bool?
                let stickied: Bool?
                let is_self: Bool?
                let preview: Preview?
                let secure_media: SecureMedia?
                let gallery_data: GalleryData?
                let media_metadata: [String: MediaMeta]?
                let crosspost_parent_list: [PostData]?
            }
            let data: PostData
        }
        let after: String?
        let children: [Child]
    }
    let data: ListingData
}
