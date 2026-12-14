import Foundation
import ZIPFoundation

struct SubtitleIssue: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

struct SubSourceHTTPError: LocalizedError {
    let status: Int
    var errorDescription: String? {
        switch status {
        case 404: return "SubSource couldn’t find this page (404). Check the title, season and language."
        case 429: return "SubSource is limiting requests (429). Try again in a few minutes."
        case 403: return "SubSource denied access (403). Try opening the listing in your browser."
        default: return "SubSource returned HTTP \(status). Try again later."
        }
    }
}

struct SubtitleQuery: Equatable {
    var title: String
    var season: Int?
    var episode: Int?
    var language: String

    init(_ source: VideoSource, language: String) {
        // Never use a signed URL, credentials or its query parameters for a search.
        title = source.title?.name ?? ""
        season = source.title?.series == false ? nil : source.seasonNumber
        episode = source.title?.series == false ? nil : source.episodeNumber
        self.language = language
    }

    var url: URL {
        let slug = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier:"en_US"))
            .replacingOccurrences(of: "['’]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        var url = URL(string:"https://subsource.net/subtitles")!.appendingPathComponent(slug)
        if let season { url.appendPathComponent("season-\(season)") }
        return url.appendingPathComponent(language)
    }

    // SubSource keeps the release year for some titles and omits it for others.
    var listings: [URL] {
        var shorter = self
        shorter.title = title.replacingOccurrences(
            of: #"(?i)[ ._(-]+(?:19|20)[0-9]{2}\)?\s*$"#, with: "", options: .regularExpression)
        guard shorter.title != title, shorter.title.rangeOfCharacter(from: .alphanumerics) != nil else {
            return [url]
        }
        return [url, shorter.url]
    }

    func matches(_ name: String) -> Bool {
        guard let episode else { return true }
        let pattern = #"(?i)(?:S(\d{1,3})[ ._-]*)?E(?:P(?:ISODE)?)?[ ._-]*(\d{1,4})(?!\d|p)"#
        let regex = try! NSRegularExpression(pattern: pattern)
        let ns = name as NSString
        let hits = regex.matches(in:name, range:NSRange(location:0,length:ns.length))
        // Keep season packs with no episode number for file selection after download.
        return hits.isEmpty || hits.contains { hit in
            let correctSeason = hit.range(at:1).location == NSNotFound || season == nil || Int(ns.substring(with:hit.range(at:1))) == season
            return correctSeason && Int(ns.substring(with:hit.range(at:2))) == episode
        }
    }
}

struct SubUpload: Identifiable {
    let id: URL
    var releases: [String]
    var author = ""
    var download: URL?
    var number: String { id.lastPathComponent }
}

struct SubtitleFile: Identifiable {
    let id: String
    let data: Data
}

enum SubSource {
    static let languages = ["farsi_persian":"Farsi / Persian", "english":"English", "arabic":"Arabic",
                            "french":"French", "german":"German", "spanish":"Spanish", "turkish":"Turkish",
                            "italian":"Italian", "portuguese":"Portuguese", "dutch":"Dutch","russian":"Russian",
                            "indonesian":"Indonesian", "vietnamese":"Vietnamese", "bengali":"Bengali","hindi":"Hindi"]
    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.timeoutIntervalForRequest = 18
        return URLSession(configuration: config)
    }()

    static func read(_ url: URL) async throws -> Data {
        let (bytes, response) = try await session.bytes(from:url)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard http.statusCode == 200 else { throw SubSourceHTTPError(status:http.statusCode) }
        let limit = 8 * 1024 * 1024
        guard response.expectedContentLength <= limit else { throw SubtitleIssue("Subtitle download too large.") }
        var data = Data()
        for try await byte in bytes {
            if data.count >= limit { throw SubtitleIssue("Subtitle download too large.") }
            data.append(byte)
        }
        return data
    }

    static func captures(_ pattern: String, _ text: String) -> [[String]] {
        guard let re = try? NSRegularExpression(pattern:pattern, options:[.caseInsensitive]) else { return [] }
        let ns = text as NSString
        return re.matches(in:text, range:NSRange(location:0,length:ns.length)).map { hit in
            (1..<hit.numberOfRanges).map { ns.substring(with:hit.range(at:$0)).replacingOccurrences(of:"&amp;",with:"&") }
        }
    }

    static func parse(_ html: String, query: SubtitleQuery) -> [SubUpload] {
        let entries = captures(#"<a\b[^>]*href="(/subtitle/[^"/]+/[^"/]+/[0-9]+)"[^>]*>([^<]+)</a>"#,html)
        var uploads = [SubUpload]()
        for row in entries {
            guard let url = URL(string:"https://subsource.net" + row[0]),
                  url.deletingLastPathComponent().lastPathComponent == query.language else { continue }
            let name = row[1].components(separatedBy:" — ").last ?? row[1]
            if let i = uploads.firstIndex(where: { $0.id == url }) {
                if !uploads[i].releases.contains(name) { uploads[i].releases.append(name) }
            } else { uploads.append(SubUpload(id:url,releases:[name])) }
        }
        return uploads.filter { $0.releases.contains(where:query.matches) }
    }

    static func search(_ query: SubtitleQuery, fetch: (URL) async throws -> Data = read)
        async throws -> (listing: URL, uploads: [SubUpload]) {
        for url in query.listings {
            try Task.checkCancellation()
            do {
                let html = String(decoding: try await fetch(url), as: UTF8.self)
                return (url, parse(html, query:query))
            } catch let error as SubSourceHTTPError where error.status == 404 {
                continue
            }
        }
        throw SubSourceHTTPError(status:404)
    }

    static func details(_ upload: SubUpload) async throws -> SubUpload {
        let html = String(decoding: try await read(upload.id), as: UTF8.self)
        var updated = upload
        updated.author = captures(#"<a\b[^>]*href="/u/\d+"[^>]*>([^<]+)</a>"#,html).map { $0[0] }.joined(separator:" · ")
        if let link = captures(#"href="(https://api\.subsource\.net/v1/subtitle/download/[a-zA-Z0-9._-]+)"#,html).first?.first {
            updated.download = URL(string:link)
        }
        return updated
    }

    static func load(_ upload: SubUpload, query: SubtitleQuery) async throws -> [SubtitleFile] {
        let item = upload.download == nil ? try await details(upload) : upload
        guard let url = item.download else { throw SubtitleIssue("No download link available. Try another translation.") }
        return try unpack(try await read(url), query:query)
    }

    static func unpack(_ data: Data, query: SubtitleQuery) throws -> [SubtitleFile] {
        guard data.starts(with: [0x50,0x4b]) else { return [SubtitleFile(id:"Subtitle.srt",data:data)] }
        let archive = try Archive(data:data, accessMode:.read)
        var files = [SubtitleFile]()
        var total = 0
        for entry in archive {
            let name = (entry.path as NSString).lastPathComponent
            guard entry.type == .file, !name.hasPrefix("."), !entry.path.contains("__MACOSX"),
                  ["srt","vtt","ass","ssa"].contains((name as NSString).pathExtension.lowercased()),
                  query.matches(name), entry.uncompressedSize < 4_000_000 else { continue }
            var content = Data()
            let crc = try archive.extract(entry) { bytes in
                total += bytes.count
                guard total < 16_000_000 else { throw SubtitleIssue("This subtitle pack is too large.") }
                content.append(bytes)
            }
            guard crc == entry.checksum else { throw SubtitleIssue("The subtitle file is damaged.") }
            files.append(SubtitleFile(id:entry.path,data:content))
        }
        guard !files.isEmpty else { throw SubtitleIssue("No supported file for this episode. Try another release.") }
        return files.sorted { a,b in
            func rank(_ name: String) -> Int {
                let n = name.lowercased()
                if n.contains("utf") { return 0 }
                return n.contains("ansi") ? 2 : 1
            }
            return rank(a.id) < rank(b.id)
        }
    }
}
