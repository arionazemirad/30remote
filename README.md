# 30Remote for Apple TV

A native Apple TV player for people who already have a **30nama** subscription. You can also paste any direct **HTTPS video link** and play it, with no account.

- Sign in by scanning a QR code with your phone. No password is typed on the TV.
- Search movies and series, pick a season, episode and quality, and play.
- Continue watching, My List and resume positions, stored on your TV.
- Subtitles: the video's own tracks, or optional search on SubSource (Persian by default), with size, color, position and timing controls.
- **Open URL**: play a direct MP4/MKV/HLS link.

> 30Remote is an independent project. It is **not affiliated with 30nama or SubSource**, sells nothing and has no ads or analytics. You need your own 30nama subscription to watch its content.

**Not on the App Store yet.** For now you install it yourself from a Mac with Xcode. The setup takes about 20 minutes the first time, then about one minute each time you reinstall.

---

## What you need

| | |
|---|---|
| **Mac** | macOS that runs the current Xcode (Apple silicon or Intel) |
| **Xcode** | Free from the Mac App Store, with the **tvOS** platform installed |
| **Apple TV** | Apple TV HD or Apple TV 4K, tvOS 17 or later |
| **Apple Account** | Any Apple Account. A free one works, and a paid developer account ($99/year) makes the app last longer (see [How long it lasts](#how-long-the-app-lasts)) |
| **Network** | Mac and Apple TV on the **same Wi‑Fi or network** for the first setup |

---

## Step 1: Install Xcode and the tvOS platform

1. Install **Xcode** from the Mac App Store and open it once. Accept the license and let it finish installing components.
2. Go to **Xcode → Settings → Components** (called **Platforms** in some versions).
3. Next to **tvOS**, click **Get** and wait for the download (several GB).
4. Go to **Xcode → Settings → Accounts**, click **+**, choose **Apple Account** and sign in. A free account is enough.

## Step 2: Download 30Remote

Open the **Terminal** app and run:

```bash
cd ~/Documents
git clone https://github.com/arionazemirad/30remote.git
cd 30remote
./Scripts/setup.sh
```

The setup script:

- downloads the video player engine (**TVVLCKit** from VideoLAN, about 120 MB) and checks it hasn't been tampered with;
- creates `Config/Local.xcconfig`, your personal signing file with a unique app ID. It stays on your Mac and is never uploaded.

> If `git` asks to install the command line developer tools, click **Install**, then run the commands again.
>
> No `git`? On the GitHub page click **Code → Download ZIP**, unzip it into Documents, then in Terminal run `cd ~/Documents/30remote-main` and `./Scripts/setup.sh`.

## Step 3: Open the project and choose your team

1. Double-click **`30Remote.xcodeproj`**, or run `open 30Remote.xcodeproj`.
2. Wait for Xcode to finish **"Resolving Package Graph"** at the top. It downloads ZIPFoundation automatically.
3. In the left sidebar click the blue **30Remote** project, then the **ThirtyRemote** target, then the **Signing & Capabilities** tab.
4. Make sure **Automatically manage signing** is checked.
5. Under **Team**, pick your name, shown as "(Personal Team)" for a free account.

If Xcode shows a red error about the bundle identifier being unavailable, open `Config/Local.xcconfig` in any text editor and change the end of the `BUNDLE_ID_PREFIX` line to something unique, for example `com.yourname.tv2`. Save the file and go back to Xcode.

## Step 4: Pair your Apple TV with Xcode (first time only)

1. On the **Apple TV**, open **Settings → Remotes and Devices → Remote App and Devices**. Leave this screen open.
2. On the **Mac**, in Xcode, choose **Window → Devices and Simulators**.
3. Your Apple TV appears in the left list under **Discovered**. Select it and click **Pair**.
4. Enter the code shown on the TV.
5. Wait until Xcode finishes "Preparing Apple TV for development". The first time this can take several minutes.

> If the Apple TV doesn't appear: put both on the same network, wake the TV, and keep the **Remote App and Devices** screen open. Restarting the Apple TV often helps.

## Step 5: Install the app

1. At the top of Xcode, next to the ▶︎ button, click the destination menu and select **your Apple TV**, not a simulator.
2. Press **⌘R** or click ▶︎.
3. The first build takes a few minutes. When it finishes, **30Remote** opens on your TV.
4. Click ■ (stop) in Xcode. The app stays installed. From now on, open **30Remote** from the TV's home screen like any other app. Your Mac can be off.

If the TV shows that the developer isn't trusted, go to **Settings → General → Privacy & Security** (or **Device Management**) on the Apple TV and trust your Apple Account. If Xcode asks you to enable **Developer Mode**, follow its prompt on the TV.

---

## Using 30Remote

**Sign in (30nama subscribers)**
1. Select **Sign in**. A QR code appears.
2. Scan it with your phone and approve the TV on 30nama.com.
3. The TV keeps its own session in its Keychain. **Sign out** removes it. Your password is never stored on the TV.

**Watch**
- Select the search field, type or dictate a title, select **Search**, then a poster.
- For series choose the **season** and **episode**, then a version (resolution and file size).
- **Show streams** switches to HLS if your plan supports it. **Refresh** gets new links if one expires.

**Open URL (no account)**
- On the home screen select **Open URL** and enter a direct `https://` link to a video file or `.m3u8` stream. **Use sample URL** plays a short test clip.
- Web pages, or links that need a browser login, won't play.

**Siri Remote while playing**
| Action | Remote |
|---|---|
| Play / pause | Play/Pause button |
| Skip ±10 s | Left / right (controls hidden) |
| Show controls | Click the center (Select) |
| Close controls, or exit | Back / Menu |

From the controls: **Subtitles** (embedded or SubSource, with Appearance and Timing), **Audio** tracks, and **Playback** (start over, speed, auto-next episode).

**Privacy**
Everything you save (My List, history, resume positions, settings) stays on your Apple TV. Use **Help & Privacy** (the **?** on the home screen) to clear the library or turn off SubSource searches. 30Remote has no server of its own. Requests go directly to 30nama, SubSource or the link you entered.

---

## How long the app lasts

| Account in Xcode | The app keeps working for | To renew |
|---|---|---|
| Free Apple Account | **7 days** | Reconnect, open the project, press ⌘R |
| Paid Apple Developer Program | **1 year** | Same |

Reinstalling over the existing app **keeps your sign-in, My List and history**. When it expires, the app simply won't open until you reinstall.

## Updating to a new version

```bash
cd ~/Documents/30remote
git pull
./Scripts/setup.sh
```

Then open the project in Xcode and press **⌘R** with your Apple TV selected.

## Troubleshooting

| Problem | Fix |
|---|---|
| "No account for team" or "Signing requires a development team" | Step 3: pick your team under Signing & Capabilities |
| "Failed to register bundle identifier" | Change `BUNDLE_ID_PREFIX` in `Config/Local.xcconfig` to something unique, then build again |
| "TVVLCKit.xcframework not found" | Run `./Scripts/setup.sh` from the `30remote` folder |
| Apple TV not listed as a destination | Pair it (Step 4). Keep the TV awake and on the same network |
| "tvOS … is not installed" | Xcode → Settings → Components, install tvOS |
| The app opens and closes immediately | It expired (see above). Press ⌘R again |
| Sign in never completes | Approve the TV on 30nama.com from the QR code. Check your subscription is active |
| A video won't play | Try another version or **Refresh**. For Open URL, the link must be a direct `https://` video, not a web page |
| Free account: "maximum number of apps" | Free accounts can sign a few apps at once. Delete an older test app from the TV, or wait 7 days |

---

## For developers

```
Sources/   Apple TV app (SwiftUI): Home, Cinema (player), Service (30nama TV API), NetworkStream (Open URL), Help
Shared/    Library, Player (VLC wrapper), Choices, SubSource, Captions
Tests/     Command-line checks (no credentials needed)
Config/    Signing.xcconfig (shared) + your Local.xcconfig (ignored)
project.yml  XcodeGen spec. Regenerate with `xcodegen generate` after adding files.
```

Build without signing:

```bash
./Scripts/setup.sh
xcodebuild -project 30Remote.xcodeproj -scheme 30Remote -destination 'generic/platform=tvOS' \
  -derivedDataPath .build CODE_SIGNING_ALLOWED=NO build
```

Run the checks:

```bash
mkdir -p .build && swiftc Shared/Library.swift Sources/Service.swift Tests/Checks.swift -o .build/checks && .build/checks
```

The 30nama integration follows the community **TV protocol notes** and uses the same public client key as other open-source 30nama TV apps. 30nama can change or block its TV service at any time.

## Third-party software

- **TVVLCKit / LibVLC 3.7.3** by VideoLAN, LGPL 2.1, dynamically linked and downloaded by `setup.sh`. Source: https://code.videolan.org/videolan/VLCKit/-/tree/3.7.3. Its license is bundled in the app.
- **ZIPFoundation 0.9.21**, MIT, via Swift Package Manager. See `Shared/ZIPFoundation-LICENSE.txt`.

## Support

Questions or problems: open an issue on this repository, or see https://arionazemirad.github.io/30remote-support/
