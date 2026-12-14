import SwiftUI

struct ChoiceList {
    let seasons: [Int]
    let season: Int?
    let episodes: [Int]
    let episode: Int?
    let options: [VideoSource]
    let other: [VideoSource]

    init(_ sources: [VideoSource], pickedSeason: Int? = nil, pickedEpisode: Int? = nil) {
        let groups = Dictionary(grouping: sources, by: \.seasonNumber)
        let available = groups.keys.compactMap { $0 }.sorted()
        seasons = available
        let selected = pickedSeason.flatMap { available.contains($0) ? $0 : nil } ?? available.first
        season = selected
        let videos = Dictionary(grouping: groups[selected] ?? [], by: \.episodeNumber)
        let numbers = videos.keys.compactMap { $0 }.sorted()
        episodes = numbers
        let number = pickedEpisode.flatMap { numbers.contains($0) ? $0 : nil } ?? numbers.first
        episode = number
        options = (videos[number] ?? []).sorted {
            (Int($0.quality?.dropLast() ?? "") ?? 0) > (Int($1.quality?.dropLast() ?? "") ?? 0)
        }
        other = (available.isEmpty ? [] : groups[nil] ?? []) + (numbers.isEmpty ? [] : videos[nil] ?? [])
    }
}

#if os(macOS)
// Playback choices can be presented independently of the Mac WebKit client.
struct PlaybackChoices: View {
    let sources: [VideoSource]
    let play: (VideoSource) -> Void
    @State private var pickedSeason: Int?
    @State private var pickedEpisode: Int?

    var body: some View {
        let model = ChoiceList(sources, pickedSeason: pickedSeason, pickedEpisode: pickedEpisode)
        let seasons = model.seasons, episodes = model.episodes
        let season = model.season, episode = model.episode
        VStack(alignment: .leading, spacing: 18) {
            if !seasons.isEmpty {
                HStack {
                    Menu("Season \(season ?? 1)") {
                        ForEach(seasons, id: \.self) { number in
                            Button("Season \(number)") { pickedSeason = number; pickedEpisode = nil }
                        }
                    }.fixedSize().controlSize(.large)
                    if !episodes.isEmpty { Text("\(episodes.count) episodes").foregroundStyle(.secondary) }
                }
            }
            if !episodes.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 70, maximum: 105), spacing: 10)], spacing: 10) {
                    ForEach(episodes, id: \.self) { number in
                        Button {
                            pickedEpisode = number
                        } label: {
                            Text("E\(number)").font(.headline.monospacedDigit()).frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .foregroundStyle(episode == number ? ink : .white)
                                .background(episode == number ? mint : .white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain).accessibilityLabel("Episode \(number)")
                    }
                }
            }
            Text(episode.map { "Episode \($0)  ·  Choose quality" } ?? "Choose quality")
                .font(.title2.bold()).padding(.top, 6)
            HStack {
                Text("QUALITY").frame(width: 95, alignment: .leading)
                Text("FORMAT")
                Spacer()
                Text("RESOLUTION").frame(width: 120, alignment: .leading)
                Text("ENCODER").frame(width: 130, alignment: .leading)
                Text("SIZE").frame(width: 90, alignment: .trailing)
            }.font(.caption.bold()).foregroundStyle(.secondary).padding(.horizontal, 18).padding(.trailing, 48)
            ForEach(model.options) { item in
                sourceButton(item)
            }
            let other = model.other
            if !other.isEmpty {
                Text("Other versions").font(.title3.bold())
                ForEach(other) { item in sourceButton(item) }
            }
        }
    }

    func sourceButton(_ item: VideoSource) -> some View {
        Button { play(item) } label: {
            HStack(spacing: 10) {
                Text(item.quality ?? "Video").font(.title3.bold()).foregroundStyle(mint)
                    .frame(width: 85, alignment: .leading)
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.releaseFormat.isEmpty ? item.formatDetails : item.releaseFormat).font(.headline)
                    Text(item.file).lineLimit(1).truncationMode(.middle).font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Text(item.resolution.isEmpty ? "—" : item.resolution).monospacedDigit().frame(width: 110, alignment: .leading)
                Text(item.encoder.isEmpty ? "—" : item.encoder).fontWeight(.medium).frame(width: 120, alignment: .leading)
                Text(item.size.isEmpty ? "—" : item.size).monospacedDigit().frame(width: 90, alignment: .trailing)
                Image(systemName: "play.circle.fill").font(.title).foregroundStyle(mint).frame(width: 38)
            }.padding(18).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
        }.buttonStyle(.plain)
    }
}

struct TitleChoices: View {
    let title: Title
    @ObservedObject var site: Browser
    @ObservedObject var library: Library
    let signIn: () -> Void
    let play: (VideoSource) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Button("Library", systemImage: "chevron.left") { site.close() }.keyboardShortcut("[")
                    Spacer()
                    Button("Refresh links", systemImage: "arrow.clockwise") { site.fetch(title) }
                        .keyboardShortcut("r").disabled(site.loading)
                }
                Night().frame(height: 160).overlay(alignment: .leading) {
                    VStack(alignment: .leading, spacing: 13) {
                        Text(title.series ? "SERIES" : "FILM").tracking(2.4).font(.caption.bold()).foregroundStyle(mint)
                        HStack(spacing: 18) {
                            Text(title.name).font(.system(size: 33, weight: .semibold, design: .serif)).lineLimit(2)
                            SaveButton(library: library, item: title).font(.title2)
                        }
                    }.padding(28)
                }.clipShape(RoundedRectangle(cornerRadius: 18))
                if let error = site.error {
                    notice("Can’t reach 30nama", icon: "wifi.exclamationmark", message: error)
                } else if site.needsLogin {
                    notice("Sign in to see available versions", icon: "person.crop.circle", message: "30nama requires a Gold subscription for download links.")
                } else if !site.media.isEmpty {
                    PlaybackChoices(sources: site.media, play: play)
                } else if site.loading {
                    HStack(spacing: 12) {
                        ProgressView().controlSize(.small)
                        Text("Looking for playable versions…").foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity).padding(58)
                } else {
                    notice("No direct links found", icon: "film", message: "Check your subscription or refresh links. This title may require the site’s own player.")
                }
            }.padding(30).frame(maxWidth: 1220).frame(maxWidth: .infinity)
        }
    }

    func notice(_ heading: String, icon: String, message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: icon).font(.largeTitle).foregroundStyle(mint)
            Text(heading).font(.title2.bold())
            Text(message).foregroundStyle(.secondary).multilineTextAlignment(.center)
            HStack {
                if site.error != nil {
                    Button("Retry") { site.fetch(title) }
                    Link("Service status", destination: URL(string: "https://status.30nama.com/en/")!)
                } else {
                    Button("Sign in to 30nama", action: signIn)
                    Button("Try again") { site.fetch(title) }
                }
            }.controlSize(.large)
        }.padding(38).frame(maxWidth: .infinity)
    }
}

#endif
