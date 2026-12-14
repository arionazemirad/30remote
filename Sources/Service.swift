import Foundation

typealias Object = [String: Any]

private extension Dictionary where Key == String, Value == Any {
    func object(_ key: String) -> Object { self[key] as? Object ?? [:] }
    func rows(_ key: String) -> [Object] { self[key] as? [Object] ?? [] }
    func text(_ key: String) -> String {
        self[key] as? String ?? (self[key] as? NSNumber)?.stringValue ?? ""
    }
}

struct ServiceError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

final class TVService: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    static let shared = TVService()
    // Keep the TV session on the original API host, including during redirects.
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    func call(_ action: String, fields: [String:String] = [:], token: String = "") async throws -> Object {
        var request = URLRequest(url: URL(string:"https://world.hana-api.com/api/v2/action/" + action)!)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.httpShouldHandleCookies = false
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField:"Content-Type")
        // Public TV platform identifier documented in the sinama v2 protocol notes.
        request.setValue("VdapnkLG9EHsSmF8yeKcb4253RAuN6YX", forHTTPHeaderField:"c-api-key")
        request.setValue("1.0.0", forHTTPHeaderField:"c-version-number")
        request.setValue("en", forHTTPHeaderField:"c-language")
        if !token.isEmpty { request.setValue(token, forHTTPHeaderField:"c-token") }
        var form = URLComponents()
        form.queryItems = fields.map { URLQueryItem(name:$0.key, value:$0.value) }
        request.httpBody = form.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B").data(using:.utf8)
        let session = URLSession(configuration:.ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data,response) = try await session.data(for:request,delegate:self)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard let body = try? JSONSerialization.jsonObject(with:data) as? Object else {
            throw ServiceError(message:"30nama is unavailable (HTTP \(http.statusCode)). Try again later.")
        }
        guard http.statusCode == 200, body["success"] as? Bool == true else {
            let message = body.text("msg")
            throw ServiceError(message:message.isEmpty ? "30nama declined this request." : message)
        }
        return body.object("result")
    }

    func search(_ query: String, page: Int) async throws -> ([Title], Int) {
        let result = try await call("search",fields:["query":query,"page":String(page)])
        let titles = result.rows("posts").compactMap { post -> Title? in
            guard let id = Int(post.text("id")) else { return nil }
            let options = post.object("options")
            let kind = options["is_series"] as? Bool == true || options.text("title_type") == "series" ? "series" : "movie"
            let poster = post.object("image").object("poster")
            let image = URL(string:poster.object("webp").text("medium")) ?? URL(string:poster.object("jpg").text("medium"))
            let name = post.object("title").text("english")
            guard !name.isEmpty else { return nil }
            let year = post.object("info").text("year")
            let display = year.isEmpty || name.hasSuffix(year) ? name : name + " " + year
            return Title(Site.home.appendingPathComponent(kind).appendingPathComponent(String(id)),name:display,poster:image)
        }
        return (Library.unique(titles), Int(result.text("pages")) ?? 1)
    }

    func sources(_ title: Title, token: String, streaming: Bool) async throws -> [VideoSource] {
        let data = try await call(streaming ? "stream" : "download",
            fields:["post_id":title.url.pathComponents[2], streaming ? "free_stream" : "free_download":"0"],token:token)
        return Self.parse(data,title:title)
    }

    static func parse(_ data: Object, title: Title) -> [VideoSource] {
        var items = [VideoSource]()
        var seen = Set<URL>()
        func add(_ link: String, _ group: Object, _ episode: String, _ quality: String) {
            guard let url = URL(string:link), Site.secure(url), seen.insert(url).inserted else { return }
            let season = group.text("season_int").isEmpty ? group.text("season") : group.text("season_int")
            let label = season.isEmpty || episode.isEmpty ? "" : "S\(season)E\(episode) "
            items.append(VideoSource(url:url,title:title,encoder:group.text("encoder"),
                resolution:group.text("resolution"),releaseFormat:label + quality,size:group.text("size")))
        }
        let seasons = data.object("download")
        for group in data.rows("download") + seasons.keys.sorted().flatMap({ seasons.rows($0) }) {
            add(group.text("dl"), group, group.text("episode"), group.text("quality"))
            for link in group.rows("link") {
                add(link.text("dl"),group,link.text("episode"),group.text("quality"))
            }
        }
        for row in data.rows("hls") {
            let info = row.object("info")
            let number = info.text("episode_number")
            for file in row.object("file").rows("m3u8") {
                for channel in ["default","2ch","6ch"] {
                    add(file.text(channel), info, number.isEmpty ? info.text("episode") : number,
                        file.text("label") + " · HLS" + (channel == "default" ? "" : " · " + channel))
                }
            }
        }
        return items
    }
}
