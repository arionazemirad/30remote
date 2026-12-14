import Combine
import Foundation
import CryptoKit

enum Site {
    static let home = URL(string: "https://30nama.com")!
    static func search(_ text: String) -> URL {
        var parts = URLComponents(url: home.appendingPathComponent("explore"), resolvingAgainstBaseURL: false)!
        parts.queryItems = [URLQueryItem(name: "q", value: text)]
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url!
    }

    static func query(from input: String) -> String {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: text), trusted(url), ["/search","/explore"].contains(url.path),
              let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "q" })?.value
        else { return text }
        return value
    }

    static func secure(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.user == nil && url.password == nil && !(url.host ?? "").isEmpty
    }

    static func trusted(_ url: URL) -> Bool {
        guard secure(url), let host = url.host?.lowercased(), url.port == nil || url.port == 443 else { return false }
        return host == "30nama.com" || host.hasSuffix(".30nama.com")
    }

    static func media(_ url: URL) -> Bool {
        secure(url) && ["mkv", "mp4", "mov", "m3u8", "m4v", "webm", "avi", "ts"].contains(url.pathExtension.lowercased())
    }
}

struct Title: Identifiable, Codable, Equatable {
    let name: String
    let url: URL
    let poster: URL?
    var id: String { url.pathComponents.prefix(3).joined(separator: "/") }
    var series: Bool { url.path.hasPrefix("/series/") }

    init?(_ url: URL, name: String = "", poster: URL? = nil) {
        guard Site.trusted(url), url.path.range(of: #"^/(series|movie|anime)/[0-9]+(/|$)"#, options: .regularExpression) != nil,
              var clean = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        clean.query = nil
        clean.fragment = nil
        guard let page = clean.url else { return nil }
        self.url = page
        self.name = name.isEmpty ? page.lastPathComponent.replacingOccurrences(of: "-", with: " ") : String(name.prefix(140))
        self.poster = poster.flatMap { url in
            guard Site.secure(url), var image = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
            image.query = nil
            image.fragment = nil
            return image.url
        }
    }

    var downloads: URL {
        var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        parts.queryItems = [URLQueryItem(name: "section", value: "download")]
        parts.fragment = "download"
        return parts.url!
    }

    static let featured = Title(URL(string: "https://30nama.com/series/720312/Nocturne-2026")!)!
    static let seed = [featured, Title(URL(string: "https://30nama.com/series/621910/Castlevania-Nocturne-2023")!, name: "Castlevania: Nocturne 2023")!]
}

struct VideoSource: Identifiable, Equatable {
    let url: URL
    let title: Title?
    var details = ""
    var encoder = ""
    var resolution = ""
    var releaseFormat = ""
    var size = ""
    var id: URL { url }
    var file: String { url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent }
    private var metadata: String {
        (releaseFormat + " " + file + " " + details).map { character -> String in
            if let n = character.wholeNumberValue, n < 10 { return String(n) }
            return String(character)
        }.joined()
    }

    private func capture(_ pattern: String) -> String? {
        let text = metadata
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let hit = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(hit.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }

    var seasonNumber: Int? {
        capture(#"(?:(?<![a-z])S(?:eason)?|فصل)[\s._:-]*(\d{1,3})(?!\d)"#).flatMap(Int.init)
    }
    var episodeNumber: Int? {
        capture(#"(?:(?<![a-z])E(?:p(?:isode)?)?|قسمت|اپیزود)[\s._:-]*(\d{1,4})(?!\d|p\b)"#).flatMap(Int.init)
    }
    var episode: String? {
        guard let seasonNumber, let episodeNumber else { return nil }
        return String(format: "S%02dE%02d", seasonNumber, episodeNumber)
    }
    var quality: String? {
        if let size = capture(#"(?<!\d)(2160|1440|1080|720|540|480|360)\s*p"#) { return size + "p" }
        return capture(#"(4K|UHD)"#) == nil ? nil : "2160p"
    }
    var formatDetails: String {
        let fields = [
            capture(#"(HEVC|[xh][. ]?26[45]|AV1)"#),
            capture(#"(WEB[. -]?DL|Blu[. -]?ray|WEBRip|HDTV|Remux)"#),
            capture(#"(HDR10\+?|HDR|Dolby Vision|10[. -]?bit)"#),
            capture(#"(\d+(?:[,.]\d+)?\s*(?:GB|MB|GiB|MiB))"#),
            url.pathExtension.isEmpty ? nil : url.pathExtension.uppercased()
        ].compactMap { $0 }
        return fields.joined(separator: "  ·  ")
    }
    var label: String {
        let fields = [episode, quality, url.pathExtension.uppercased()].compactMap { $0 }.filter { !$0.isEmpty }
        return fields.isEmpty ? "Video" : fields.joined(separator: "  ·  ")
    }
    var key: String? {
        // Never store a link or its query. Avoid collisions for anonymous HLS manifests.
        guard let title, !title.series || episode != nil else { return nil }
        return SHA256.hash(data: Data((title.id + (episode ?? "")).utf8)).map { String(format: "%02x", $0) }.joined()
    }
    func next(in choices: [VideoSource]) -> VideoSource? {
        guard let seasonNumber, let episodeNumber, let title else { return nil }
        let target = String(format: "S%02dE%02d", seasonNumber, episodeNumber + 1)
        let matches = choices.filter { $0.title?.id == title.id && $0.episode == target && $0.quality == quality && $0.url.host == url.host }
        #if os(tvOS)
        // Several encoders or audio variants can share the same vertical resolution.
        let profile = releaseFormat.split(separator:" ").dropFirst()
        let exact = matches.filter {
            $0.encoder == encoder && $0.releaseFormat.split(separator:" ").dropFirst().elementsEqual(profile)
        }
        if exact.count == 1 { return exact[0] }
        #endif
        return matches.count == 1 ? matches[0] : nil
    }
}

struct Watch: Codable, Identifiable {
    let title: Title
    let id: String
    let episode: String?
    var seconds: Int
    var duration: Int
}

final class Library: ObservableObject {
    private let defaults: UserDefaults
    @Published var saved: [Title] { didSet { store(saved, "saved") } }
    @Published var history: [Watch] { didSet { store(history, "history") } }
    @Published var cache: [Title] { didSet { store(cache, "catalog") } }

    init(_ defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func read<T: Decodable>(_ key: String) -> [T] {
            guard let data = defaults.data(forKey: key) else { return [] }
            return (try? JSONDecoder().decode([T].self, from: data)) ?? []
        }
        saved = read("saved")
        history = read("history")
        cache = read("catalog")
    }

    private func store<T: Encodable>(_ items: [T], _ key: String) {
        defaults.set(try? JSONEncoder().encode(items), forKey: key)
    }

    func toggle(_ item: Title) {
        if saved.contains(where: { $0.id == item.id }) { saved.removeAll { $0.id == item.id } }
        else { saved.insert(item, at: 0) }
    }

    static func unique(_ items: [Title]) -> [Title] {
        var ids = Set<String>()
        return items.filter { ids.insert($0.id).inserted }
    }

    func local(_ query: String) -> [Title] {
        Self.unique(saved + history.map(\.title) + cache + Title.seed).filter {
            query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)
        }
    }

    func record(_ stream: VideoSource, _ seconds: Int, _ duration: Int) {
        guard let id = stream.key, let title = stream.title, seconds > 0 else { return }
        history = Array(([Watch(title: title, id: id, episode: stream.episode, seconds: seconds, duration: duration)]
                         + history.filter { $0.id != id }).prefix(100))
    }
}
