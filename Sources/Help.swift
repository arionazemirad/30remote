import SwiftUI

struct PlayerHelp: View {
    @EnvironmentObject var library: Library
    @AppStorage("enableSubSource") private var enabled = false
    @State private var preview = false
    @State private var confirm = false
    @State private var cleared = false
    let reset: () -> Void

    var body: some View {
        VStack(alignment:.leading,spacing:28) {
            RemoteBrand(size:48)
            Text("Help & Privacy").font(.title.bold())
            Text("Open URL plays a direct HTTPS media link without sign-in. For 30nama, search for a title, choose a version, then press Select to play. Back hides the controls first, then exits playback. An existing 30nama subscription is required for subscriber videos.")
            HStack(spacing:24) {
                Button("Play sample") { preview = true }.accessibilityIdentifier("sample")
                NavigationLink("Privacy policy") { Policy() }
                Button("Clear library") { confirm = true }
            }
            Text("External subtitles").font(.headline)
            Text("When enabled, SubSource receives the title, season, language and your IP address when you open Subtitles. You can still use embedded tracks when this is off.")
            Button(enabled ? "SubSource is on • Turn off" : "Enable SubSource") { enabled.toggle() }
            if cleared { Text("Library cleared.") }
            Spacer()
        }
        .buttonStyle(TVButton())
        .background(Tone.backdrop.ignoresSafeArea())
        .alert("Clear saved titles, history and recent results on this TV?",isPresented:$confirm) {
            Button("Clear library",role:.destructive) {
                library.saved = []; library.history = []; library.cache = []
                reset(); cleared = true
            }
            Button("Cancel",role:.cancel) {}
        }
        .fullScreenCover(isPresented:$preview) {
            if let file = Bundle.main.url(forResource:"Dusk",withExtension:"mp4") {
                Cinema(source:VideoSource(url:file,title:nil),choices:[],library:library)
            } else { Text("Sample video unavailable.") }
        }
    }
}

private struct Policy: View {
    var body: some View {
        ScrollView {
            if let file = Bundle.main.url(forResource:"Privacy",withExtension:"txt"),
               let policy = try? String(contentsOf:file,encoding:.utf8) {
                VStack(alignment:.leading,spacing:24) {
                    ForEach(policy.components(separatedBy:"\n\n"),id:\.self) { paragraph in
                        Text(paragraph).font(.system(size:34)).fixedSize(horizontal:false,vertical:true)
                            .frame(maxWidth:.infinity,alignment:.leading).padding(18).focusable()
                    }
                }.padding(24)
            }
        }.navigationTitle("Privacy policy")
    }
}
