<p align="center">
  <img src="docs/screenshots/player.jpg" alt="30Remote playing a video on Apple TV" width="820">
</p>

<h1 align="center">30Remote for Apple TV</h1>

<p align="center">
  <b>Watch your 30nama subscription on Apple TV, or play any video link.</b><br>
  Native tvOS app · Siri Remote friendly · Persian subtitles · Free
</p>

<p align="center">
  <b>English</b> · <a href="README.fa.md">فارسی</a>
</p>

---

## ✨ What it does

| | |
|---|---|
| 🔎 **Search & watch** | Find movies and series, choose season, episode and quality, and press Play |
| 📱 **Easy sign-in** | Scan a QR code with your phone. No password is typed on the TV |
| 🔗 **Open URL** | Play any direct `https://` video or live stream, no account needed |
| 💬 **Subtitles** | Built-in tracks or SubSource search (Persian by default), with size, color and timing controls |
| ⏯ **Pick up where you left off** | Continue watching, My List and resume points, all saved on your TV |
| 🔒 **Private** | No ads, no tracking, no server of its own |

<p align="center">
  <img src="docs/screenshots/search.jpg" width="49%" alt="Search results">
  <img src="docs/screenshots/sign-in.jpg" width="49%" alt="Sign in with a QR code">
</p>
<p align="center">
  <img src="docs/screenshots/open-url.jpg" width="49%" alt="Open URL">
  <img src="docs/screenshots/subtitles.jpg" width="49%" alt="Subtitle settings">
</p>

> **Independent project.** 30Remote is not affiliated with 30nama or SubSource. You need your own 30nama subscription to watch its content.

---

## 📋 Before you start

You need **all four**:

- ✅ A **Mac** (Apple silicon or Intel) that can run the latest Xcode
- ✅ An **Apple TV HD or Apple TV 4K** on tvOS 17 or later
- ✅ An **Apple Account**. Your normal free one is fine
- ✅ The Mac and Apple TV on the **same Wi‑Fi**

⏱ About **20 minutes** the first time, then **1 minute** each time you reinstall.

> 💡 This app isn't on the App Store yet, so you install it yourself with Apple's free developer tool, **Xcode**. Just follow the steps.

---

## 🚀 Install in 5 steps

### Step 1: Get Xcode

1. Open the **App Store** on your Mac, search for **Xcode** and install it. It's free but large, so give it some time.
2. Open Xcode once and click **Install** if it asks for extra components.
3. Go to **Xcode → Settings → Components** and click **Get** next to **tvOS**.
4. Go to **Xcode → Settings → Accounts**, click **＋**, choose **Apple Account** and sign in.

### Step 2: Download 30Remote

Open the **Terminal** app (press ⌘ Space and type *Terminal*). Copy and paste this, then press Return:

```bash
cd ~/Documents && git clone https://github.com/arionazemirad/30remote.git && cd 30remote && ./Scripts/setup.sh
```

You should see **`Done. Open 30Remote.xcodeproj in Xcode.`** at the end.

<details>
<summary>It says "git: command not found" or asks to install developer tools</summary>

Click **Install** in the window that appears, wait for it to finish, then paste the command again.

Or skip git entirely: on this page click the green **Code** button → **Download ZIP**, unzip it into your **Documents** folder, then in Terminal run:

```bash
cd ~/Documents/30remote-main && ./Scripts/setup.sh
```
</details>

### Step 3: Open the project and pick your account

```bash
open 30Remote.xcodeproj
```

1. Wait until the top of Xcode stops saying **"Resolving Package Graph…"**.
2. Click the blue **30Remote** icon at the top of the left sidebar.
3. Under **TARGETS**, click **ThirtyRemote**, then the **Signing & Capabilities** tab.
4. Tick **Automatically manage signing**.
5. In **Team**, choose your name. It says *(Personal Team)* for a free account.

<details>
<summary>Red error: bundle identifier "is not available"</summary>

Open the file `Config/Local.xcconfig` in TextEdit and change the end of the `BUNDLE_ID_PREFIX` line to something unique, for example `com.yourname.tv2`. Save, then go back to Xcode.
</details>

### Step 4: Connect your Apple TV (first time only)

1. On the **Apple TV**: **Settings → Remotes and Devices → Remote App and Devices**. Keep this screen open.
2. On the **Mac**, in Xcode: **Window → Devices and Simulators**.
3. Your Apple TV appears on the left. Click it, then **Pair**.
4. Type the code shown on your TV.
5. Wait for **"Preparing Apple TV for development"** to finish. The first time can take a few minutes.

### Step 5: Install 🎉

1. At the top of Xcode, click the device menu next to ▶︎ and choose **your Apple TV**.
2. Press **⌘R** or click ▶︎.
3. After a few minutes **30Remote opens on your TV**.
4. Click ■ **Stop** in Xcode. The app stays on your TV's home screen, and you can turn your Mac off.

<details>
<summary>The TV says the developer isn't trusted, or asks for Developer Mode</summary>

On the Apple TV open **Settings → General → Privacy & Security** (or **Device Management**) and trust your Apple Account. If Xcode mentions **Developer Mode**, follow the prompt on the TV, let it restart, then press ⌘R again.
</details>

---

## 📺 Using 30Remote

### Sign in (30nama subscribers)

<img src="docs/screenshots/sign-in.jpg" width="420" align="right" alt="Sign in screen">

1. Select **Sign in** at the top right.
2. **Scan the QR code** with your phone's camera.
3. **Approve** the TV on 30nama.com.

That's it. The TV remembers you. **Sign out** removes the session from the TV.

<br clear="right">

### Find something to watch

1. Select the **search field**, type or 🎙 dictate a title, then select **Search**.
2. Pick a poster.
3. For series, choose the **season** and **episode**.
4. Pick a version. Higher resolution means a bigger file, so choose a smaller one on slow internet.

> If a link stops working, select **Refresh**. **Show streams** switches to adaptive streaming if your plan includes it.

### Play a link with Open URL

<img src="docs/screenshots/open-url.jpg" width="420" align="right" alt="Open URL">

Select **Open URL** on the home screen, enter a direct `https://` link to a video (`.mp4`, `.mkv`, `.m3u8`…) and press **Play**. Try **Use sample URL** first.

Web pages, and links that need a browser login, won't play.

<br clear="right">

### Siri Remote cheat sheet

| I want to… | Press |
|---|---|
| Play / pause | ⏯ Play/Pause |
| Skip back / forward 10 s | ◀︎ / ▶︎ on the touch surface (controls hidden) |
| Show the controls | Click the center |
| Change subtitles or audio | Show controls → **Subtitles** / **Audio** |
| Speed, start over, auto-next | Show controls → **Playback** |
| Hide controls, then exit | **Back** (‹ or Menu) |

### Subtitles

Show controls → **Subtitles**:
- **Show subtitles** picks a built-in track, or searches **SubSource** (turn it on once in Help & Privacy).
- **Appearance** sets size, color, background and position.
- **Subtitle timing** fixes subtitles that come too early or too late.

### Help & Privacy

<img src="docs/screenshots/help.jpg" width="420" align="right" alt="Help and Privacy">

Select **?** on the home screen to:
- play a **sample video**,
- read the privacy policy,
- **clear your library** (history, My List),
- turn SubSource subtitle search on or off.

All of your data stays on your Apple TV.

<br clear="right">

---

## ⏳ Keeping it installed

| Your Apple Account in Xcode | The app keeps working for |
|---|---|
| Free | **7 days** |
| Paid Apple Developer Program ($99/year) | **1 year** |

When it expires the app won't open. **Reinstall with ⌘R** (Step 5). Your sign-in, My List and history are kept.

## 🔄 Updating

```bash
cd ~/Documents/30remote && git pull && ./Scripts/setup.sh && open 30Remote.xcodeproj
```

Then press **⌘R** with your Apple TV selected.

---

## 🛠 Troubleshooting

| Problem | Fix |
|---|---|
| "Signing requires a development team" | Step 3, choose your **Team** |
| "Failed to register bundle identifier" | Change `BUNDLE_ID_PREFIX` in `Config/Local.xcconfig` |
| "TVVLCKit.xcframework not found" | Run `./Scripts/setup.sh` inside the `30remote` folder |
| Apple TV doesn't show up in Xcode | Same Wi‑Fi, TV awake, **Remote App and Devices** screen open. Restart the TV |
| "tvOS is not installed" | Xcode → Settings → Components → **Get** tvOS |
| App opens then closes right away | It expired, so reinstall with ⌘R |
| Free account: "maximum number of apps" | Delete another test app from the TV, or wait 7 days |
| Sign-in never finishes | Approve the TV on 30nama.com and check your subscription |
| A video won't play | Try another version or **Refresh**. For Open URL, use a direct video link, not a web page |

Still stuck? [Open an issue](https://github.com/arionazemirad/30remote/issues) with a screenshot of the error.

---

<details>
<summary><b>For developers</b></summary>

```
Sources/   Apple TV app (SwiftUI): Home, Cinema (player), Service (30nama TV API), NetworkStream (Open URL), Help
Shared/    Library, Player (VLC wrapper), Choices, SubSource, Captions
Tests/     Command-line checks (no credentials needed)
Config/    Signing.xcconfig (shared) + your Local.xcconfig (git-ignored)
project.yml  XcodeGen spec. Run `xcodegen generate` after adding files.
```

Unsigned build and checks:

```bash
./Scripts/setup.sh
xcodebuild -project 30Remote.xcodeproj -scheme 30Remote -destination 'generic/platform=tvOS' \
  -derivedDataPath .build CODE_SIGNING_ALLOWED=NO build
mkdir -p .build && swiftc Shared/Library.swift Sources/Service.swift Tests/Checks.swift -o .build/checks && .build/checks
```

The 30nama integration follows the community TV protocol notes and uses the same public client key as other open-source 30nama TV apps. 30nama can change or block its TV service at any time.

**Third-party software**
- **TVVLCKit / LibVLC 3.7.3** by VideoLAN, LGPL 2.1, dynamically linked and downloaded by `setup.sh` with a SHA-256 check. [Source](https://code.videolan.org/videolan/VLCKit/-/tree/3.7.3).
- **ZIPFoundation 0.9.21**, MIT, via Swift Package Manager.
</details>

<p align="center"><sub>Questions? <a href="https://arionazemirad.github.io/30remote-support/">Support page</a> · <a href="https://github.com/arionazemirad/30remote/issues">Issues</a></sub></p>
