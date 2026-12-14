import Foundation

@main struct Checks {
    static func main() async throws {
        let show = Title.featured
        let link = "https://example.org/video.mkv"
        let group: Object = ["season_int":3,"encoder":"PSA","quality":"1080p","link":[
            ["episode":"1","dl":link],["episode":"2","dl":"https://example.org/another.mkv"],
            ["episode":"3","dl":"http://example.org/not-secure"]]]
        let episodes = TVService.parse(["download":["s3":[group]]],title:show)
        precondition(episodes.map(\.episode) == ["S03E01","S03E02"] && episodes[0].encoder == "PSA")
        let hls: Object = ["info":["season":2,"episode_number":4],"file":["m3u8":[["label":"720p","default":link,"2ch":link]]]]
        let streams = TVService.parse(["hls":[hls]],title:show)
        precondition(streams.count == 1 && streams[0].episode == "S02E04" && streams[0].quality == "720p")
        let movies = TVService.parse(["download":[["dl":link,"resolution":"3840x2160"]]],title:show)
        precondition(movies.first?.resolution == "3840x2160")
        print("Movie, season, episode, quality, HLS and HTTPS checks passed")
        if CommandLine.arguments.contains("--live") {
            let api = TVService.shared
            let (movies,_) = try await api.search("The Odyssey 2026",page:1)
            precondition(movies.contains { $0.url.lastPathComponent == "672982" && !$0.series })
            let (shows,_) = try await api.search("Silo",page:1)
            precondition(shows.contains { $0.name.contains("Silo") && $0.series })
            let result = try await api.call("qrlogin_code")
            guard let code = result["code"] as? String, !code.isEmpty else { fatalError("No pairing code") }
            precondition(result["url"] as? String == "https://30nama.com/auth/" + code)
            print("Live movie, TV and pairing code checks passed")
        }
    }
}
