import SwiftUI
import UniformTypeIdentifiers

struct Cue {
    let start: Double
    let end: Double
    let text: String

    static func decode(_ data: Data) throws -> [Cue] {
        let encoding = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.windowsArabic.rawValue)))
        let hasBOM = data.starts(with:[255,254]) || data.starts(with:[254,255])
        guard let raw = String(data:data,encoding: hasBOM ? .utf16 : .utf8) ?? String(data:data,encoding:encoding) else {
            throw SubtitleIssue("Couldn’t read the text encoding.")
        }
        func seconds(_ input: String) -> Double? {
            let parts = input.trimmingCharacters(in:.whitespaces).replacingOccurrences(of:",",with:".").split(separator:":")
            guard (2...3).contains(parts.count) else { return nil }
            var result = 0.0
            for part in parts {
                guard let value = Double(part), value.isFinite, value >= 0 else { return nil }
                result = result * 60 + value
            }
            return result
        }
        var cues = [Cue]()
        func add(_ a: String, _ b: String, _ lines: String) {
            guard let start = seconds(a), let end = seconds(b), end > start else { return }
            let text = lines.replacingOccurrences(of:#"<[^>]*>|\{\\[^}]*\}"#,with:"",options:.regularExpression)
                .replacingOccurrences(of:"\\N",with:"\n").replacingOccurrences(of:"&amp;",with:"&")
                .trimmingCharacters(in:.whitespacesAndNewlines)
            if !text.isEmpty { cues.append(Cue(start:start,end:end,text:text)) }
        }
        let lines = raw.replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\r",with:"\n").components(separatedBy:"\n")
        var index = 0
        while index < lines.count {
            let line = lines[index]
            index += 1
            if line.hasPrefix("Dialogue:") {
                let parts = line.split(separator:",",maxSplits:9,omittingEmptySubsequences:false).map(String.init)
                if parts.count == 10 { add(parts[1],parts[2],parts[9]) }
                continue
            }
            let time = line.components(separatedBy:"-->")
            guard time.count == 2, let end = time[1].split(whereSeparator:\.isWhitespace).first else { continue }
            let first = index
            while index < lines.count && !lines[index].trimmingCharacters(in:.whitespaces).isEmpty && !lines[index].contains("-->") { index += 1 }
            add(time[0],String(end),lines[first..<index].joined(separator:"\n"))
        }
        guard !cues.isEmpty else { throw SubtitleIssue("No timed captions found in this file.") }
        return cues.sorted { $0.start < $1.start }
    }

    static func active(_ cues: [Cue], seconds: Double, delay: Double, speed: Double) -> String {
        let time = (seconds - delay) * speed
        var low = 0, high = cues.count
        while low < high {
            let mid = (low + high) / 2
            if cues[mid].start <= time { low = mid + 1 } else { high = mid }
        }
        return cues[max(0,low-6)..<low].filter { time < $0.end }.map(\.text).joined(separator:"\n")
    }
}

@MainActor
final class Captions: ObservableObject {
    @Published var line = ""
    @Published var name = ""
    @Published var speed = 1.0
    @Published var delay = 0.0
    @Published var files = [SubtitleFile]()
    @Published var uploads = [SubUpload]()
    @Published var listing: URL?
    @Published var query: SubtitleQuery?
    @Published var busy = ""
    @Published var issue = ""
    @Published var enabled = true { didSet { if enabled && !name.isEmpty { disableVLC?() } } }
    private var work: Task<Void,Never>?
    private var cues = [Cue]()
    private var source: VideoSource?
    private var disableVLC: (() -> Void)?

    func reset(_ item: VideoSource?, disable: (() -> Void)? = nil) {
        work?.cancel()
        work = nil
        source = item
        disableVLC = disable
        listing = nil
        query = nil
        busy = ""; issue = ""; name = ""; line = ""
        files = []; uploads = []; cues = []
        delay = 0; speed = 1; enabled = true
    }

    func tick(_ seconds: Double) {
        let next = enabled ? Cue.active(cues,seconds:seconds,delay:delay,speed:speed) : ""
        if line != next { line = next }
    }

    func find(_ request: SubtitleQuery) {
        work?.cancel()
        listing = request.url
        query = request
        uploads = []; issue = ""
        guard !request.title.isEmpty else { busy = ""; return }
        busy = "Finding translations…"
        work = Task {
            do {
                let (resolved, results) = try await SubSource.search(request)
                try Task.checkCancellation()
                listing = resolved
                uploads = results
                busy = ""
                if results.isEmpty { issue = "No matches. Check the title, year, episode or language." }
                for item in results.prefix(16) {
                    guard !Task.isCancelled else { return }
                    if let updated = try? await SubSource.details(item), !Task.isCancelled,
                       let i = uploads.firstIndex(where: { $0.id == item.id }) { uploads[i] = updated }
                }
            } catch { if !Task.isCancelled { busy = ""; issue = error.localizedDescription } }
        }
    }

    func select(_ item: SubUpload) {
        guard let query else { return }
        work?.cancel()
        busy = "Loading subtitles…"; issue = ""
        work = Task {
            do {
                let fetched = try await SubSource.load(item, query:query)
                try Task.checkCancellation()
                try install(fetched)
                busy = ""
            } catch { if !Task.isCancelled { busy = ""; issue = error.localizedDescription } }
        }
    }

    func install(_ choices: [SubtitleFile]) throws {
        for file in choices {
            if let parsed = try? Cue.decode(file.data) {
                disableVLC?()
                files = choices
                cues = parsed
                name = file.id
                line = ""; issue = ""; enabled = true
                delay = 0; speed = 1
                return
            }
        }
        throw SubtitleIssue("No readable subtitle tracks. Try another file.")
    }

    func switchFile(_ file: SubtitleFile) {
        let previous = files
        do { try install([file]); files = previous } catch { issue = error.localizedDescription }
    }

    #if os(macOS)
    func local() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["srt","vtt","ass","ssa","zip"].compactMap { .init(filenameExtension:$0) }
        guard panel.runModal() == .OK, let url = panel.url, let source else { return }
        work?.cancel(); busy = ""
        do {
            guard (try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0) < 16_000_000 else { throw SubtitleIssue("File too large.") }
            let data = try Data(contentsOf:url)
            let request = query ?? SubtitleQuery(source,language:"farsi_persian")
            if url.pathExtension.lowercased() == "zip" { try install(SubSource.unpack(data,query:request)) }
            else { try install([SubtitleFile(id:url.lastPathComponent,data:data)]) }
        } catch { issue = error.localizedDescription }
    }
    #endif
}

enum CaptionPalette: String, CaseIterable {
    case white, yellow, mint, cyan, black, navy, gray
    var color: Color {
        switch self {
        case .white: return .white
        case .yellow: return .yellow
        case .mint: return .mint
        case .cyan: return .cyan
        case .black: return .black
        case .navy: return Color(red:0.04,green:0.08,blue:0.2)
        case .gray: return .gray
        }
    }
}

struct CaptionText: View {
    let text: String
    var scale = 1.0
    @AppStorage("sub.foreground") var foreground = CaptionPalette.white
    @AppStorage("sub.background") var background = CaptionPalette.black
    @AppStorage("sub.opacity") var opacity = 0.68
    @AppStorage("sub.size") var size = 30.0
    var body: some View {
        Text(verbatim:text).multilineTextAlignment(.center).font(.system(size:size*scale,weight:.semibold))
            .foregroundStyle(foreground.color).shadow(color:.black.opacity(0.8),radius:2,y:1)
            .padding(.horizontal,12).padding(.vertical,5).background(background.color.opacity(opacity),in:RoundedRectangle(cornerRadius:6))
    }
}

struct CaptionLayer: View {
    @ObservedObject var captions: Captions
    @AppStorage("sub.height") private var height = 0.08
    var body: some View {
        GeometryReader { geo in
            if !captions.line.isEmpty && captions.enabled {
                CaptionText(text:captions.line,scale:min(1.6,max(0.65,geo.size.width/1050)))
                    .padding(.horizontal,25).padding(.bottom,geo.size.height * height)
                    .frame(width:geo.size.width,height:geo.size.height,alignment:.bottom)
            }
        }.allowsHitTesting(false)
    }
}
