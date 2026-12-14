import SwiftUI
import Security
import CoreImage.CIFilterBuiltins

@main
struct LumaTV: App {
    @StateObject private var library = Library()
    @StateObject private var account = TVAccount()
    var body: some Scene {
        WindowGroup {
            Home().environmentObject(library).environmentObject(account)
                .preferredColorScheme(.dark).tint(Tone.accent)
        }
    }
}

@MainActor
final class TVAccount: ObservableObject {
    private let key: [String:Any] = [
        kSecClass as String:kSecClassGenericPassword,
        kSecAttrService as String:"com.arionazemirad.Luma.tv",
        kSecAttrAccount as String:"30nama TV"
    ]
    @Published private(set) var token = ""
    init() {
        var query = key
        query[kSecReturnData as String] = true
        var value: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary,&value) == errSecSuccess, let data = value as? Data {
            token = String(decoding:data,as:UTF8.self)
        }
    }
    func save(_ value: String) throws {
        var item = key
        item[kSecValueData as String] = Data(value.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(item as CFDictionary,nil) == errSecSuccess else {
            throw ServiceError(message:"Couldn’t save this session in Keychain.")
        }
        token = value
    }
    func clear() {
        SecItemDelete(key as CFDictionary)
        token = ""
    }
}

struct PairTV: View {
    @EnvironmentObject var account: TVAccount
    @Environment(\.dismiss) var dismiss
    @State private var address = ""
    @State private var issue = ""
    @State private var attempt = 0
    var body: some View {
        VStack(spacing:34) {
            RemoteBrand(size:52)
            Text("Connect to 30nama").font(.title.bold())
            Text("Independent companion for 30nama subscribers").font(.system(size:30))
            if !issue.isEmpty {
                Text(issue)
                Button("New code") { attempt += 1 }
            } else if address.isEmpty { ProgressView() }
            else {
                Text("Scan with your phone and approve this TV on 30nama.")
                if let qr = image {
                    Image(uiImage:qr).interpolation(.none).resizable().frame(width:360,height:360)
                        .padding(48).background(.white,in:RoundedRectangle(cornerRadius:24))
                }
                Text(address).font(.headline.monospaced())
            }
            Button("Cancel") { dismiss() }
        }.task(id:attempt) {
            address = ""; issue = ""
            do {
                let result = try await TVService.shared.call("qrlogin_code")
                guard let code = result["code"] as? String,
                      code.range(of:"^[a-zA-Z0-9_-]{4,80}$",options:.regularExpression) != nil else {
                    throw ServiceError(message:"Invalid sign-in code.")
                }
                address = "https://30nama.com/auth/" + code
                for _ in 0..<118 {
                    try await Task.sleep(for:.seconds(5))
                    do {
                        let answer = try await TVService.shared.call("qrlogin_login",fields:["auth_code":code])
                        try Task.checkCancellation()
                        if let value = answer["token"] as? String, !value.isEmpty {
                            try account.save(value)
                            dismiss()
                            return
                        }
                    } catch let error as ServiceError where error.message == "CODE_NOT_USED" { continue }
                }
                issue = "This code expired."
            } catch { if !Task.isCancelled { issue = error.localizedDescription } }
        }
    }
    var image: UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(address.utf8)
        guard let output = filter.outputImage, let cg = CIContext().createCGImage(output,from:output.extent) else { return nil }
        return UIImage(cgImage:cg)
    }
}

struct Home: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var account: TVAccount
    @State private var query = ""
    @State private var term = ""
    @State private var page = 1
    @State private var pages = 1
    @State private var results = [Title]()
    @State private var busy = false
    @State private var error = ""
    @State private var pairing = false
    @State private var confirm = false
    @State private var refresh = 0
    func poster(_ item: Title, resume: Bool = false) -> some View {
        let watch = resume ? library.history.first(where:{$0.title.id == item.id}) : nil
        return NavigationLink { Editions(title:item) } label: {
            VStack(alignment:.leading,spacing:12) {
                AsyncImage(url:item.poster) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { ZStack { Tone.tile; Image(systemName:item.series ? "tv" : "film").font(.largeTitle) } }
                }.frame(width:264,height:380).clipped()
                .overlay(alignment:.bottom) {
                    if let watch, watch.duration > 0 {
                        Rectangle().fill(.black.opacity(0.8)).frame(height:10)
                            .overlay(alignment:.leading) {
                                Rectangle().fill(Tone.red).frame(width:264 * min(1,Double(watch.seconds)/Double(watch.duration)))
                            }
                    }
                }.clipShape(RoundedRectangle(cornerRadius:14))
                Text(item.name).font(.system(size:30,weight:.semibold)).lineLimit(2,reservesSpace:true)
                if let watch {
                    Text([watch.episode,watch.duration > 0 ? "\(max(1,(watch.duration-watch.seconds+59)/60)) min left" : "Resume"].compactMap{$0}.joined(separator:"  ·  "))
                        .font(.system(size:26,weight:.medium))
                }
            }.frame(width:264,alignment:.leading)
        }.buttonStyle(TVButton())
    }
    @ViewBuilder func rail(_ name: String,_ items: [Title],resume: Bool = false) -> some View {
        if !items.isEmpty {
            VStack(alignment:.leading,spacing:0) {
                Text(name).font(.system(size:42,weight:.bold)).padding(.leading,20)
                ScrollView(.horizontal) {
                    LazyHStack(alignment:.top,spacing:26) {
                        ForEach(items) { item in poster(item,resume:resume) }
                    }.padding(20)
                }.scrollIndicators(.hidden).focusSection()
            }
        }
    }
    var shelves: some View {
        let recent = Library.unique(library.history.map(\.title))
        let ongoing = recent.filter { item in
            guard let record = library.history.first(where:{$0.title.id == item.id}) else { return false }
            return record.seconds > 5 && (record.duration == 0 || record.seconds+15 < record.duration)
        }
        let other = Library.unique(library.cache + Title.seed).filter { item in
            !(recent + library.saved).contains(where:{$0.id == item.id})
        }
        return VStack(alignment:.leading,spacing:30) {
            rail("Continue watching",ongoing,resume:true)
            rail("My list",library.saved)
            rail("Watch again",recent.filter { !ongoing.contains($0) })
            rail(library.cache.isEmpty ? "Explore" : "Recently browsed",other)
        }
    }
    func search() {
        term = Site.query(from:query)
        page = 1; pages = 1; results = []; refresh += 1
    }
    var body: some View {
        NavigationStack {
            VStack(alignment:.leading,spacing:36) {
                HStack(spacing:24) {
                    RemoteBrand(size:46)
                    NavigationLink("Open URL") { NetworkStream() }.accessibilityIdentifier("openURL")
                    TextField("Search 30nama",text:$query).onSubmit(search)
                    Button("Search",action:search)
                    Button("Library") { query = ""; search() }
                    NavigationLink {
                        PlayerHelp { query = ""; search() }
                    } label: { Image(systemName:"questionmark.circle") }
                    .accessibilityLabel("Help & Privacy").accessibilityIdentifier("help")
                    Button(account.token.isEmpty ? "Sign in" : "Sign out") {
                        if account.token.isEmpty { pairing = true } else { confirm = true }
                    }
                }
                .buttonStyle(TVButton()).focusSection()
                if !term.isEmpty {
                    HStack {
                        Text(term).font(.system(size:42,weight:.bold)).lineLimit(1)
                        if busy { ProgressView() }
                        Spacer()
                        if pages > 1 {
                            Button("Previous") { page -= 1; refresh += 1 }.disabled(page == 1)
                            Text("\(page) of \(pages)")
                            Button("Next") { page += 1; refresh += 1 }.disabled(page >= pages)
                        }
                    }.buttonStyle(TVButton())
                }
                if !error.isEmpty { Text(error).foregroundStyle(.orange) }
                ScrollView {
                    if term.isEmpty { shelves }
                    else {
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:316),spacing:20)],spacing:30) {
                            ForEach(results) { item in poster(item) }
                        }.padding(20)
                    }
                }.id(refresh).scrollIndicators(.hidden)
            }
            .background(Tone.backdrop.ignoresSafeArea())
            .sheet(isPresented:$pairing) { PairTV() }
            .alert("Sign out of this TV?",isPresented:$confirm) {
                Button("Sign out",role:.destructive) { account.clear() }
                Button("Cancel",role:.cancel) {}
            }
            .task(id:refresh) {
                busy = false; error = ""
                guard !term.isEmpty else { return }
                busy = true
                do {
                    let (items,total) = try await TVService.shared.search(term,page:page)
                    try Task.checkCancellation()
                    results = items; pages = total
                    library.cache = Array(Library.unique(items + library.cache).prefix(60))
                    if items.isEmpty { error = "No titles found." }
                } catch { if Task.isCancelled { return }; results = []; self.error = error.localizedDescription }
                busy = false
            }
        }
    }
}

struct Editions: View {
    let title: Title
    @EnvironmentObject var account: TVAccount
    @EnvironmentObject var library: Library
    @State private var sources = [VideoSource]()
    @State private var season: Int?
    @State private var episode: Int?
    @State private var selected: VideoSource?
    @State private var pairing = false
    @State private var streaming = false
    @State private var retry = 0
    @State private var message = ""
    var body: some View {
        let choices = ChoiceList(sources,pickedSeason:season,pickedEpisode:episode)
        VStack(alignment:.leading,spacing:32) {
            HStack {
                Text(title.name).font(.system(size:48,weight:.bold)).lineLimit(2)
                Spacer()
                Button(library.saved.contains(where:{$0.id == title.id}) ? "✓ My list" : "+ My list") { library.toggle(title) }
                Button(streaming ? "Show encodes" : "Show streams") { streaming.toggle() }
                Button("Refresh") { retry += 1 }
            }
            if account.token.isEmpty { Button("Sign in to watch") { pairing = true } }
            else if !message.isEmpty { Text(message) }
            else if sources.isEmpty { ProgressView() }
            else {
                if !choices.seasons.isEmpty {
                    row("Season",choices.seasons,choices.season) { season = $0; episode = nil }
                }
                if !choices.episodes.isEmpty { row("Episode",choices.episodes,choices.episode) { episode = $0 } }
                Text(streaming ? "Choose a stream" : "Choose a version").font(.system(size:36,weight:.bold))
                ScrollView {
                    LazyVStack(spacing:18) {
                        ForEach(choices.options + choices.other) { item in
                            Button { selected = item } label: {
                                HStack {
                                    Image(systemName:"play.fill")
                                    Text(item.releaseFormat.isEmpty ? item.label : item.releaseFormat)
                                    Spacer()
                                    Text([item.encoder,item.resolution,item.size].filter{!$0.isEmpty}.joined(separator:"   ·   "))
                                }.frame(maxWidth:.infinity)
                            }
                        }
                    }.padding(.horizontal,32).padding(.vertical,10)
                }.id(choices.options.first?.id)
            }
            Spacer(minLength:0)
        }
        .buttonStyle(TVButton())
        .background {
            ZStack(alignment:.trailing) {
                Tone.backdrop
                if let url = title.poster {
                    AsyncImage(url:url) { image in
                        image.resizable().scaledToFill().frame(width:800,height:1080).clipped()
                    } placeholder: { Color.clear }
                    .mask(LinearGradient(colors:[.clear,.white],startPoint:.leading,endPoint:.trailing))
                    .opacity(0.22)
                }
            }.ignoresSafeArea()
        }
        .sheet(isPresented:$pairing) { PairTV() }
        .fullScreenCover(item:$selected) { item in Cinema(source:item,choices:sources,library:library) }
        .task(id:"\(retry)-\(streaming)-\(account.token.isEmpty)") {
            sources = []; message = ""
            guard !account.token.isEmpty else { return }
            do {
                let result = try await TVService.shared.sources(title,token:account.token,streaming:streaming)
                try Task.checkCancellation()
                sources = result
                if result.isEmpty { message = "No versions available. Try switching playback mode." }
                if season == nil, let recent = library.history.first(where:{$0.title.id == title.id}),
                   let match = result.first(where:{$0.key == recent.id}) {
                    season = match.seasonNumber; episode = match.episodeNumber
                }
            } catch {
                if Task.isCancelled { return }
                if (error as? ServiceError)?.message.lowercased() == "login required" { account.clear() }
                message = error.localizedDescription
            }
        }
    }
    func row(_ name: String, _ values: [Int], _ current: Int?, _ action: @escaping (Int)->Void) -> some View {
        HStack {
            Text(name).font(.headline)
            ScrollView(.horizontal) {
                HStack(spacing:24) {
                    ForEach(values,id:\.self) { value in
                        Button(value == current ? "✓ \(value)" : String(value)) { action(value) }.buttonStyle(TVButton(active:value == current))
                    }
                }.padding(20)
            }
        }.frame(height:108)
    }
}
