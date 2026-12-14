import SwiftUI
import TVVLCKit

struct Surface: UIViewRepresentable {
    let video: UIView
    func makeUIView(context: Context) -> UIView { video }
    func updateUIView(_ uiView: UIView, context: Context) {}
}


struct RemoteBrand: View {
    let size: CGFloat
    var body: some View {
        HStack(spacing:0) {
            Text("30").fontWeight(.black).foregroundStyle(Tone.red)
            Text("Remote").fontWeight(.bold).foregroundStyle(.white)
        }
        .font(.system(size:size,design:.rounded)).tracking(-1).fixedSize()
        .accessibilityElement(children:.ignore).accessibilityLabel("30Remote")
    }
}

enum Tone {
    static let base = Color(red:0.048,green:0.038,blue:0.046)
    static let tile = Color(red:0.145,green:0.119,blue:0.13)
    static let accent = Color(red:1,green:0.365,blue:0.39)
    static let red = Color(red:0.96,green:0.075,blue:0.16)
    static let backdrop = LinearGradient(colors:[Color(red:0.26,green:0.025,blue:0.053),base,.black],
                                         startPoint:.topLeading,endPoint:.bottomTrailing)
}

// Keep label and fill together so tvOS focus never puts a pale label on white.
struct TVButton: ButtonStyle {
    var active = false
    func makeBody(configuration: Configuration) -> some View {
        Face(label:configuration.label,active:active,pressed:configuration.isPressed)
    }
    private struct Face: View {
        let label: ButtonStyleConfiguration.Label
        let active: Bool
        let pressed: Bool
        @Environment(\.isFocused) var focused
        @Environment(\.isEnabled) var enabled
        var body: some View {
            label.font(.system(size:32,weight:.semibold))
                .foregroundStyle(focused ? Color.black : active ? Tone.accent : .white)
                .padding(.horizontal,26).padding(.vertical,16).frame(minHeight:76)
                .background(focused ? Color.white : Tone.tile,in:RoundedRectangle(cornerRadius:16))
                .overlay(RoundedRectangle(cornerRadius:16).stroke(active && !focused ? Tone.accent : .clear,lineWidth:3))
                .opacity(enabled ? 1 : 0.5)
                .scaleEffect(pressed ? 0.97 : focused ? 1.025 : 1)
                .animation(.easeOut(duration:0.15),value:focused)
        }
    }
}

enum Panel: String {
    case subtitles = "Subtitles", audio = "Audio", playback = "Playback"
    case language = "Language", style = "Appearance", sync = "Subtitle timing"
    case speed = "Playback speed", embedded = "Embedded subtitles", edit = "Edit search"
    case files = "Subtitle files", ink = "Text color", paper = "Background color"
}

enum PlayerOverlay: Equatable {
    case video, controls, settings(Panel)

    // Only a second Back, with the video already clear, may leave playback.
    var backDestination: PlayerOverlay? { self == .video ? nil : .video }
}

// The remote needs a Select target during playback, but it must never draw
// a system button background over the movie, even when focused or pressed.
private struct VideoRemoteStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

struct Cinema: View {
    @StateObject private var player: Player
    let source: VideoSource
    let choices: [VideoSource]
    @State private var overlay = PlayerOverlay.controls
    @State private var activity = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @FocusState private var focused: Bool

    init(source: VideoSource, choices: [VideoSource], library: Library) {
        self.source = source; self.choices = choices
        _player = StateObject(wrappedValue: Player(library))
    }

    func time(_ seconds: Int) -> String {
        String(format:"%d:%02d:%02d",seconds/3600,seconds/60%60,seconds%60)
    }
    func reveal() {
        if overlay == .video { overlay = .controls }
        activity += 1
    }
    func hide() { overlay = .video }
    var body: some View {
        ZStack {
            Color.black
            Surface(video:player.video)
            if case let .settings(panel) = overlay {
                TVSettings(player:player,captions:player.captions,root:panel) {
                    hide()
                }.id(player.stream?.id)
            } else {
                CaptionLayer(captions:player.captions).padding(.bottom,overlay == .controls ? 240 : 0)
                if !player.status.isEmpty {
                    Text(player.status).font(.headline).padding(28).background(Tone.base,in:RoundedRectangle(cornerRadius:18))
                }
                if overlay == .controls {
                    transport.transition(.opacity).onAppear { focused = true }
                } else {
                    Button(action:reveal) { Color.clear.frame(width:64,height:64).contentShape(Rectangle()) }
                        .buttonStyle(VideoRemoteStyle())
                        .focusEffectDisabled()
                        .accessibilityLabel("Show playback controls")
                        .onMoveCommand { direction in
                            switch direction {
                            case .left: player.seek(player.seconds-10)
                            case .right: player.seek(player.seconds+10)
                            default: reveal()
                            }
                        }
                }
            }
        }
        .ignoresSafeArea()
        .onPlayPauseCommand { player.toggle(); reveal() }
        .onExitCommand {
            if let destination = overlay.backDestination { overlay = destination }
            else { dismiss() }
        }
        .onChange(of:focused) { _,value in if value { activity += 1 } }
        .onAppear {
            guard player.stream == nil else { return }
            player.play(source,choices:choices)
            if source.url.isFileURL {
                let text = "1\n00:00:00,000 --> 00:00:14,999\nThe sun slips behind the hills.\n\n2\n00:00:15,000 --> 00:00:30,000\nEvening settles over the valley."
                try? player.captions.install([SubtitleFile(id:"Dusk.srt",data:Data(text.utf8))])
            }
        }
        .onDisappear { player.stop(); UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of:phase) { _,value in if value != .active && player.playing { player.engine.pause() } }
        .onChange(of:player.playing) { _,value in
            UIApplication.shared.isIdleTimerDisabled = value
            reveal()
        }
        .task(id:activity) {
            do { try await Task.sleep(for:.seconds(6)) } catch { return }
            if player.playing && overlay == .controls && focused { withAnimation { hide() } }
        }
    }
    var transport: some View {
        VStack {
            Spacer()
            VStack(alignment:.leading,spacing:24) {
                HStack(alignment:.lastTextBaseline,spacing:24) {
                    Text(player.stream?.title?.name ?? (source.url.isFileURL ? "Dusk" : "Network stream")).font(.system(size:46,weight:.bold)).lineLimit(1)
                    if player.stream?.title != nil, let episode = player.stream?.episode { Text(episode).foregroundStyle(Tone.accent) }
                    Spacer()
                    Text(time(player.seconds) + "   /   " + time(player.duration))
                        .font(.system(size:32,weight:.medium)).monospacedDigit().fixedSize()
                }
                GeometryReader { geo in
                    let fraction = min(1,Double(player.seconds)/Double(max(1,player.duration)))
                    Capsule().fill(.white.opacity(0.35))
                        .overlay(alignment:.leading) { Capsule().fill(Tone.red).frame(width:geo.size.width*fraction) }
                }.frame(height:9).accessibilityLabel("Progress")
                HStack(spacing:18) {
                    Button { player.seek(player.seconds-30); reveal() } label: { Image(systemName:"gobackward.30") }.accessibilityLabel("Back 30 seconds")
                    Button { player.toggle(); reveal() } label: { Image(systemName:player.playing ? "pause.fill" : "play.fill") }
                        .accessibilityLabel(player.playing ? "Pause" : "Play").focused($focused)
                    Button { player.seek(player.seconds+30); reveal() } label: { Image(systemName:"goforward.30") }.accessibilityLabel("Forward 30 seconds")
                    if let next = player.stream?.next(in:choices) {
                        Button { player.play(next,choices:choices); reveal() } label: { Image(systemName:"forward.end.fill") }.accessibilityLabel("Next episode")
                    }
                    Spacer()
                    Button { overlay = .settings(.subtitles) } label: { Label("Subtitles",systemImage:"captions.bubble") }
                    Button { overlay = .settings(.audio) } label: { Label("Audio",systemImage:"waveform") }
                    Button { overlay = .settings(.playback) } label: { Label("Playback",systemImage:"slider.horizontal.3") }
                    Button(action:hide) { Image(systemName:"chevron.down") }.accessibilityLabel("Hide controls")
                }.buttonStyle(TVButton())
            }.padding(.horizontal,94).padding(.bottom,62).padding(.top,100)
                .background(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.black.opacity(0.9),location:0.32),.init(color:.black,location:1)],startPoint:.top,endPoint:.bottom))
        }
    }
}

struct TVSettings: View {
    @ObservedObject var player: Player
    @ObservedObject var captions: Captions
    @AppStorage("enableSubSource") var enabled = false
    @AppStorage("sub.language") var language = "farsi_persian"
    @AppStorage("sub.foreground") var foreground = CaptionPalette.white
    @AppStorage("sub.background") var background = CaptionPalette.black
    @AppStorage("sub.opacity") var opacity = 0.68
    @AppStorage("sub.size") var size = 30.0
    @AppStorage("sub.height") var height = 0.08
    @AppStorage("autoNext") var autoNext = false
    @State private var query = ""
    @State private var season = ""
    @State private var episode = ""
    let root: Panel
    let close: () -> Void
    @State private var path = [Panel]()
    @State private var downloading = false
    var page: Panel { path.last ?? root }
    var languageName: String { SubSource.languages[language] ?? language }
    var sample: Bool { player.stream?.url.isFileURL == true }
    var series: Bool { player.stream?.title?.series == true }
    func back() { if path.isEmpty { close() } else { path.removeLast() } }
    func find() {
        guard let source = player.stream, !query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return }
        var request = SubtitleQuery(source,language:language)
        request.title = query.trimmingCharacters(in:.whitespacesAndNewlines)
        request.season = series ? Int(season) : nil
        request.episode = series ? Int(episode) : nil
        captions.find(request)
    }
    var body: some View {
        HStack(alignment:.top,spacing:72) {
            VStack(alignment:.leading,spacing:26) {
                RemoteBrand(size:36)
                Text(page.rawValue).font(.system(size:58,weight:.bold))
                Text([player.stream?.title?.name,player.stream?.episode].compactMap{$0}.joined(separator:"  ·  "))
                    .font(.system(size:34,weight:.medium)).foregroundStyle(.white.opacity(0.86)).lineLimit(3)
                if root == .subtitles {
                    if !sample && enabled { Text(languageName).foregroundStyle(Tone.accent) }
                    if [.style,.ink,.paper,.sync].contains(page) {
                        CaptionText(text:captions.line.isEmpty ? (language == "farsi_persian" ? "زیرنویس فارسی" : "Subtitle preview") : captions.line)
                            .frame(maxWidth:.infinity,minHeight:170).background(Color.black,in:RoundedRectangle(cornerRadius:16))
                    }
                    if !captions.busy.isEmpty { Text(captions.busy) }
                    if !captions.issue.isEmpty { Text(captions.issue).foregroundStyle(.orange).fixedSize(horizontal:false,vertical:true) }
                }
                Spacer()
                if !path.isEmpty {
                    Button(action:back) { Label("Previous menu",systemImage:"chevron.left") }
                }
                Button(action:close) { Label("Return to video",systemImage:"chevron.down") }
            }.frame(width:550,alignment:.leading).padding(.vertical,24).focusSection()
            ScrollView {
                VStack(alignment:.leading,spacing:16) { content }
                    .frame(maxWidth:.infinity).padding(24)
            }.id(page).focusSection()
        }
        .font(.system(size:32,weight:.medium)).foregroundStyle(.white).buttonStyle(TVButton())
        .padding(.horizontal,90).padding(.vertical,60).background(Tone.backdrop)
        .onAppear {
            guard let source = player.stream, root == .subtitles, !sample else { return }
            if source.title == nil {
                query = captions.query?.title ?? ""
                return
            }
            let initial = captions.query ?? SubtitleQuery(source,language:language)
            query = initial.title; season = initial.season.map(String.init) ?? ""
            episode = initial.episode.map(String.init) ?? ""
            if enabled && captions.query == nil { captions.find(initial) }
        }
        .onChange(of:captions.busy) { _,value in
            if downloading && value.isEmpty {
                downloading = false
                if captions.issue.isEmpty && !captions.name.isEmpty {
                    if captions.files.count > 1 { path = [.files] } else { close() }
                }
            }
        }
    }

    func row(_ title: String, _ value: String = "", checked: Bool = false, action: @escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:20) {
                Text(verbatim:title).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                Spacer()
                if !value.isEmpty { Text(value).fixedSize() }
                Image(systemName:checked ? "checkmark.circle.fill" : "chevron.right").font(.system(size:26,weight:.bold))
            }.frame(maxWidth:.infinity)
        }.buttonStyle(TVButton(active:checked))
    }
    func link(_ panel: Panel, _ value: String = "") -> some View {
        row(panel.rawValue,value) { path.append(panel) }
    }
    func rate(_ n: Double) -> String { n.formatted(.number.precision(.fractionLength(0...2))) + "×" }

    @ViewBuilder var content: some View {
        switch page {
        case .subtitles: finder
        case .audio: tracks(true)
        case .embedded: tracks(false)
        case .playback:
            link(.speed,rate(player.rate))
            if series { row("Play next episode",autoNext ? "On" : "Off") { autoNext.toggle() } }
            if player.seekable { row("Start over") { player.seek(0); close() } }
        case .speed:
            ForEach([0.5,0.75,1.0,1.25,1.5,2.0],id:\.self) { speed in
                row(rate(speed),checked:player.rate == speed) { player.rate = speed; back() }
            }
        case .language:
            ForEach(SubSource.languages.keys.sorted { a,b in
                let first = ["farsi_persian","english"]
                let i = first.firstIndex(of:a) ?? 2, j = first.firstIndex(of:b) ?? 2
                return i == j ? a < b : i < j
            },id:\.self) { code in
                row(SubSource.languages[code] ?? code,checked:language == code) {
                    language = code; find(); back()
                }
            }
        case .edit:
            Text("Title and year")
            TextField("Title",text:$query)
            if series {
                Text("Season")
                TextField("Season number",text:$season)
                Text("Episode")
                TextField("Episode number",text:$episode)
            }
            row("Search SubSource") { find(); back() }.disabled(query.isEmpty)
        case .files:
            ForEach(captions.files) { file in
                row(file.id,checked:captions.name == file.id) {
                    captions.switchFile(file)
                    if captions.issue.isEmpty { close() }
                }
            }
        case .style:
            link(.ink,foreground.rawValue.capitalized)
            link(.paper,background.rawValue.capitalized)
            adjust("Background opacity",$opacity,0.05,0...1,opacity.formatted(.percent.precision(.fractionLength(0))))
            adjust("Text size",$size,2,16...60,String(Int(size)))
            adjust("Position",$height,0.02,0...0.6,height.formatted(.percent.precision(.fractionLength(0))))
            row("Restore appearance") { foreground = .white; background = .black; opacity = 0.68; size = 30; height = 0.08 }
        case .ink,.paper:
            ForEach(CaptionPalette.allCases,id:\.self) { color in
                row(color.rawValue.capitalized,checked:(page == .ink ? foreground : background) == color) {
                    if page == .ink { foreground = color } else { background = color }
                    back()
                }
            }
        case .sync:
            adjust("Delay",$captions.delay,0.1,-120...120,String(format:"%+.1f s",captions.delay))
            adjust("Subtitle speed",$captions.speed,0.001,0.5...2,String(format:"%.1f%%",captions.speed*100))
            Text("Positive delay shows subtitles later. Increase speed if they gradually fall behind.").padding(.vertical,12)
            row("23.976 → 25 fps") { captions.speed = 25 / 23.976 }
            row("25 → 23.976 fps") { captions.speed = 23.976 / 25 }
            row("Reset timing") { captions.delay = 0; captions.speed = 1 }
        }
    }

    @ViewBuilder var finder: some View {
        if !sample && enabled { link(.language,languageName) }
        if !captions.name.isEmpty {
            row("Show subtitles",captions.enabled ? "On" : "Off") {
                captions.enabled.toggle()
                if captions.enabled { player.engine.currentVideoSubTitleIndex = -1 }
            }
            if captions.files.count > 1 { link(.files) }
        }
        HStack(spacing:18) { link(.style); link(.sync) }
        if sample {
            Text("Sample captions are included with the video.")
        } else if !enabled {
            link(.embedded)
            Text("SubSource will receive your title, season, language and IP address. You can turn this off in Help & Privacy.")
            if player.stream?.title == nil {
                row("Enable SubSource") { enabled = true; path.append(.edit) }
            } else {
                row("Enable SubSource and search") { enabled = true; find() }
            }
        } else {
            link(.embedded)
            searchResults
        }
    }
    @ViewBuilder var searchResults: some View {
        HStack(spacing:18) {
            link(.edit)
            if !query.isEmpty { row("Search again") { find() } }
        }
        Text("SubSource  ·  \(captions.uploads.count) results").font(.system(size:34,weight:.bold)).padding(.top,16)
        ForEach(captions.uploads) { item in
            Button {
                downloading = true
                captions.select(item)
            } label: {
                VStack(alignment:.leading,spacing:10) {
                    Text(item.author.isEmpty ? "Translation #"+item.number : item.author)
                    Text((item.releases.first ?? "").replacingOccurrences(of:".",with:" "))
                        .font(.system(size:29,weight:.regular)).fixedSize(horizontal:false,vertical:true)
                }.frame(maxWidth:.infinity,alignment:.leading).multilineTextAlignment(.leading)
            }.disabled(downloading)
        }
    }
    @ViewBuilder func tracks(_ audio: Bool) -> some View {
        let engine = player.engine
        let indexes = (audio ? engine.audioTrackIndexes : engine.videoSubTitlesIndexes) as? [NSNumber] ?? []
        let names = (audio ? engine.audioTrackNames : engine.videoSubTitlesNames) as? [String] ?? []
        let current = audio ? engine.currentAudioTrackIndex : engine.currentVideoSubTitleIndex
        if names.isEmpty { Text("No tracks available") }
        ForEach(0..<min(indexes.count,names.count),id:\.self) { i in
            row(names[i],checked:current == indexes[i].int32Value) {
                if audio { engine.currentAudioTrackIndex = indexes[i].int32Value }
                else { captions.enabled = false; engine.currentVideoSubTitleIndex = indexes[i].int32Value }
                close()
            }
        }
    }
    func adjust(_ name: String,_ binding: Binding<Double>,_ step: Double,_ limits: ClosedRange<Double>,_ value: String) -> some View {
        HStack(spacing:24) {
            Text(name)
            Spacer()
            Button("−") { binding.wrappedValue = max(limits.lowerBound,binding.wrappedValue-step) }.accessibilityLabel("Decrease "+name)
            Text(value).monospacedDigit().frame(minWidth:158)
            Button("+") { binding.wrappedValue = min(limits.upperBound,binding.wrappedValue+step) }.accessibilityLabel("Increase "+name)
        }
    }
}
