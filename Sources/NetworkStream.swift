import SwiftUI

enum StreamAddress {
    static func parse(_ text: String) -> URL? {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.contains(where: { $0.isWhitespace || $0 == "\\" }),
              let url = URL(string: input, encodingInvalidCharacters: false),
              url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil,
              url.port.map({ (1...65535).contains($0) }) ?? true else { return nil }
        return url
    }
}

struct NetworkStream: View {
    @EnvironmentObject private var library: Library
    @State private var address = ""
    @State private var selected: VideoSource?
    @State private var invalid = false

    func play() {
        guard let url = StreamAddress.parse(address) else { invalid = true; return }
        selected = VideoSource(url:url, title:nil)
        address = ""
    }

    var body: some View {
        VStack(alignment:.leading, spacing:32) {
            RemoteBrand(size:42)
            Text("Open URL").font(.system(size:68,weight:.bold))
            Text("Enter a direct HTTPS video or live stream link. No sign-in required.")
            TextField("https://…", text:$address)
                .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                .onSubmit(play).onChange(of:address) { _,_ in invalid = false }
            HStack(spacing:28) {
                Button { play() } label: { Label("Play", systemImage:"play.fill") }
                    .accessibilityIdentifier("streamPlay")
                Button("Use sample URL") {
                    address = "https://arionazemirad.github.io/30remote-support/Dusk.mp4"
                }.accessibilityIdentifier("streamSample")
                Button("Clear") { address = ""; invalid = false }
            }.buttonStyle(TVButton())
            if invalid {
                Text("Use a valid HTTPS address without spaces, a username or a password.").foregroundStyle(Tone.accent)
            }
            Text("Use trusted links you have permission to play. The media host receives your request and IP address. Links aren’t saved to your library.")
                .foregroundStyle(.white.opacity(0.8)).fixedSize(horizontal:false,vertical:true)
        }
        .frame(maxWidth:1240,alignment:.leading)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Tone.backdrop.ignoresSafeArea())
        .fullScreenCover(item:$selected) { item in
            Cinema(source:item,choices:[],library:library)
        }
    }
}
