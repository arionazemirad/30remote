import SwiftUI
#if os(tvOS)
import TVVLCKit
#else
import VLCKit
#endif
import UniformTypeIdentifiers

@MainActor
final class Player: ObservableObject {
    #if os(tvOS)
    let video = UIView()
    #else
    let video = VLCVideoView(frame: NSRect(x: 0, y: 0, width: 900, height: 540))
    #endif
    let engine = VLCMediaPlayer(options: ["--quiet", "--no-video-title-show", "--network-caching=1300"])
    let library: Library
    let captions = Captions()
    private var captionTimer: Timer?
    @Published var rate = 1.0 { didSet { engine.rate = Float(rate) } }
    @Published var stream: VideoSource?
    @Published var playing = false
    @Published var status = ""
    @Published var seconds = 0
    @Published var duration = 0
    @Published var volume = 85.0 { didSet { engine.audio?.volume = Int32(volume) } }
    @Published var seekable = false
    var choices = [VideoSource]()
    private var resume = 0
    private var timer: Timer?
    private var started = Date()
    private var hasPlayed = false
    private var lastSaved = 0

    init(_ library: Library) {
        self.library = library
        #if os(tvOS)
        video.backgroundColor = .black
        engine.drawable = video
        #else
        video.backColor = .black
        engine.setVideoView(video)
        #endif
    }

    func play(_ item: VideoSource, choices: [VideoSource] = []) {
        stop()
        captions.reset(item) { [weak self] in self?.engine.currentVideoSubTitleIndex = -1 }
        self.choices = choices
        stream = item
        seconds = 0
        duration = 0
        lastSaved = 0
        seekable = false
        hasPlayed = false
        resume = 0
        if let watch = library.history.first(where: { $0.id == item.key }),
           watch.seconds > 5 && watch.seconds + 15 < watch.duration {
            resume = watch.seconds
        }
        status = "Opening video…"
        engine.media = VLCMedia(url: item.url)
        #if os(macOS)
        engine.audio?.volume = Int32(volume)
        #endif
        started = Date()
        engine.play()
        engine.rate = Float(rate)
        captionTimer = Timer.scheduledTimer(withTimeInterval:0.08,repeats:true) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.captions.name.isEmpty else { return }
                self.captions.tick(Double(self.engine.time.intValue)/1000)
            }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func stop() {
        timer?.invalidate()
        captionTimer?.invalidate()
        captions.reset(nil)
        guard let item = stream else { return }
        library.record(item, seconds, duration)
        engine.stop()
        engine.media = nil
        stream = nil
        choices = []
        playing = false
    }

    func tick() {
        guard let item = stream else { return }
        let state = engine.state
        playing = engine.isPlaying
        if playing || state == .paused {
            hasPlayed = true
            status = ""
            seekable = engine.isSeekable
            seconds = max(0, Int(engine.time.intValue) / 1000)
            duration = max(0, Int(engine.media?.length.intValue ?? 0) / 1000)
            if seekable && resume > 0 && duration > resume {
                seek(resume)
                resume = 0
            }
            if abs(lastSaved - seconds) >= 5 {
                library.record(item, seconds, duration)
                lastSaved = seconds
            }
        } else if state == .ended || (state == .stopped && hasPlayed && duration > 0 && seconds + 2 >= duration) {
            timer?.invalidate()
            seconds = max(seconds, duration)
            library.record(item, seconds, duration)
            status = "Playback finished"
            if UserDefaults.standard.bool(forKey: "autoNext"), let next = item.next(in: choices) {
                play(next, choices: choices)
            }
        } else if state == .error || (state == .stopped && (hasPlayed || Date().timeIntervalSince(started) > 3))
                    || (!hasPlayed && Date().timeIntervalSince(started) > 40) {
            timer?.invalidate()
            engine.stop()
            status = "Couldn’t play this link. Try a fresh video link or use the site player."
        }
    }

    func toggle() {
        if timer?.isValid == false, let stream { play(stream, choices: choices) }
        else if playing { engine.pause() } else { engine.play() }
    }

    func seek(_ time: Int) {
        guard seekable else { return }
        seconds = max(0, min(duration, time))
        engine.time = VLCTime(int: Int32(clamping: seconds * 1000))
    }

    #if os(macOS)
    func subtitles() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["srt", "vtt", "ass", "ssa", "sub"].compactMap { UTType(filenameExtension: $0) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        _ = engine.addPlaybackSlave(url, type: .subtitle, enforce: true)
    }
    #endif
}

#if os(macOS)
struct Screen: NSViewRepresentable {
    let view: VLCVideoView
    func makeNSView(context: Context) -> VLCVideoView { view }
    func updateNSView(_ nsView: VLCVideoView, context: Context) {}
}

func timestamp(_ seconds: Int) -> String {
    seconds >= 3600 ? String(format: "%d:%02d:%02d", seconds/3600, seconds/60%60, seconds%60)
                    : String(format: "%d:%02d", seconds/60, seconds%60)
}

struct PlayerView: View {
    @ObservedObject var player: Player
    @State private var sliding: Double?
    @State private var showSubtitles = false
    @State private var cinema = false
    @AppStorage("autoNext") private var autoNext = false
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                Button("Back", systemImage: "chevron.left") {
                    if cinema { cinema = false } else if showSubtitles { showSubtitles = false } else { player.stop() }
                }.keyboardShortcut(.cancelAction)
                Text(player.stream?.title?.name ?? "Direct stream").font(.headline).lineLimit(1)
                Text(player.stream?.label ?? "").foregroundStyle(.secondary)
                Spacer()
                Toggle("Auto-next", isOn: $autoNext).toggleStyle(.switch).controlSize(.small)
                if let next = player.stream?.next(in: player.choices) {
                    Button("Next episode", systemImage: "forward.end.fill") { player.play(next, choices: player.choices) }
                }
                Button("Hide controls",systemImage:"rectangle.dashed") {
                    showSubtitles = false
                    cinema.toggle()
                }.keyboardShortcut("t").help("Hide controls for TV viewing. Click the video to restore them.")
            }.padding().frame(height:cinema ? 0 : nil).opacity(cinema ? 0 : 1).clipped()
            HStack(spacing:0) {
              ZStack {
                Color.black
                Screen(view: player.video)
                CaptionLayer(captions:player.captions)
                if cinema {
                    Color.clear.contentShape(Rectangle()).onTapGesture { cinema = false }
                }
                if !player.status.isEmpty {
                    Text(player.status).padding(16).background(.ultraThinMaterial, in: Capsule())
                }
              }
              if showSubtitles, let source = player.stream {
                  SubtitlePanel(captions: player.captions, source: source) { showSubtitles = false }
                    .id(source.id)
              }
            }
            VStack(spacing: 12) {
                HStack {
                    Text(timestamp(Int(sliding ?? Double(player.seconds))))
                    Slider(value: Binding(get: { sliding ?? Double(player.seconds) }, set: { sliding = $0 }),
                           in: 0...Double(max(1, player.duration))) { editing in
                        if !editing, let sliding { player.seek(Int(sliding)); self.sliding = nil }
                    }.disabled(!player.seekable || player.duration < 1)
                    Text(timestamp(player.duration))
                }.font(.caption.monospacedDigit())
                HStack(spacing: 21) {
                    Image(systemName: "speaker.wave.2.fill")
                    Slider(value: $player.volume, in: 0...100).frame(width: 100).accessibilityLabel("Volume")
                    Spacer()
                    Button("Back 10 seconds", systemImage: "gobackward.10") { player.seek(player.seconds - 10) }
                        .keyboardShortcut(.leftArrow, modifiers: []).disabled(!player.seekable)
                    Button("Play or pause", systemImage: player.playing ? "pause.fill" : "play.fill") { player.toggle() }
                        .keyboardShortcut(.space, modifiers: []).font(.title)
                    Button("Forward 10 seconds", systemImage: "goforward.10") { player.seek(player.seconds + 10) }
                        .keyboardShortcut(.rightArrow, modifiers: []).disabled(!player.seekable)
                    Spacer()
                    Menu(String(format:"%g×",player.rate)) {
                        ForEach([0.5,0.75,1,1.25,1.5,1.75,2],id: \.self) { rate in
                            Button(String(format:"%g×",rate)) { player.rate = rate }
                        }
                    }.menuStyle(.borderlessButton).fixedSize().help("Video speed")
                    Button("Find and style subtitles",systemImage:"captions.bubble.fill") { cinema = false; showSubtitles.toggle() }
                        .foregroundStyle(showSubtitles ? mint : .white).help("SubSource, appearance and sync (⌘S)").keyboardShortcut("s")
                    tracks(audio: true)
                    tracks(audio: false)
                    Button("Full screen", systemImage: "arrow.up.left.and.arrow.down.right") { NSApp.keyWindow?.toggleFullScreen(nil) }
                }.buttonStyle(.plain).font(.title3).labelStyle(.iconOnly)
            }.padding(22).frame(height:cinema ? 0 : nil).opacity(cinema ? 0 : 1).clipped()
        }.background(Color(white: 0.075)).onChange(of:player.status) { _, status in
            if status.contains("Couldn’t") || status == "Playback finished" { cinema = false }
        }
    }

    private func tracks(audio: Bool) -> some View {
        let engine = player.engine
        let indexes = (audio ? engine.audioTrackIndexes : engine.videoSubTitlesIndexes) as? [NSNumber] ?? []
        let names = (audio ? engine.audioTrackNames : engine.videoSubTitlesNames) as? [String] ?? []
        return Menu {
            ForEach(0..<min(indexes.count, names.count), id: \.self) { i in
                Button(names[i]) {
                    if audio { engine.currentAudioTrackIndex = indexes[i].int32Value }
                    else { player.captions.enabled = false; engine.currentVideoSubTitleIndex = indexes[i].int32Value }
                }
            }
            if !audio {
                Button("SubSource and style…") { showSubtitles = true }
                Button("Add text subtitles…") { player.captions.local() }
                Button("Load with VLC…") { player.captions.enabled = false; player.subtitles() }
            }
        } label: { Label(audio ? "Audio" : "Subtitles", systemImage: audio ? "waveform" : "list.bullet") }
            .menuStyle(.borderlessButton).fixedSize().help(audio ? "Audio tracks" : "Subtitles")
    }
}

#endif
