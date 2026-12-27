<p align="center">
  <a href="https://abdullcadre.github.io/"><img src="docs/images/banner.png" alt="Smart TV Remote: your phone is the remote of your TV. Android and desktop app made with B4X. By Abdul Cadre." width="100%"></a>
</p>

<p align="center">
  Created by <a href="https://abdullcadre.github.io/"><strong>Abdul Cadre</strong></a>, software developer, lecturer and ICT trainer in Mozambique<br>
  <a href="https://abdullcadre.github.io/">Portfolio</a> &middot; <a href="https://www.linkedin.com/in/abdullcadre">LinkedIn</a> &middot; <a href="mailto:abdullcadre@gmail.com">Email</a>
</p>

# Smart TV Remote

Smart TV Remote controls Android TVs over Wi-Fi, from the phone (Android) or from the computer (Windows, macOS and Linux). It is a remote, a touchpad, a keyboard, a file manager and a marquee. It works in Portuguese and English, with a light and a dark theme.

**[Get it on Google Play](https://play.google.com/store/apps/details?id=com.abdullcadre.smarttvremote)** (free, Android)

**[See the page of the app and try the remote in the browser](https://abdullcadre.github.io/smarttvremote/en/)**

It is written in [B4X](https://www.b4x.com) and talks to the TV with ADB over the network (port 5555), so it also works with TVs that have no official remote app. The protocol, the authentication, the file transfer and the discovery are small, reusable modules, without external libraries.

> **Project status: version 1.4.1.** The Android app is on [Google Play](https://play.google.com/store/apps/details?id=com.abdullcadre.smarttvremote). To build it, or the desktop app, see [Getting started](#getting-started).

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Getting started](#getting-started)
- [How to use](#how-to-use)
- [Connection methods](#connection-methods)
- [Project structure](#project-structure)
- [Reusable modules](#reusable-modules)
- [How it works](#how-it-works)
- [Colours](#colours)
- [Troubleshooting](#troubleshooting)
- [Google Play](#google-play)
- [Roadmap](#roadmap)
- [Privacy](#privacy)
- [Author](#author)
- [License](#license)

## Features

### Phone app (B4A)

The bar has five pages; **Tools** opens the other four.

| Page | What it does |
|---|---|
| **Remote** | Power, D-pad + OK in a ring of light, volume and channels in arcs, numeric keypad, back, home, EXIT, source, channel list, SETUP, rewind, play/pause, fast forward, YouTube / Netflix / Prime Video. Mute, play/pause, volume and power follow the **real TV state**. |
| **Touchpad** | Swipe to move, tap = OK, long press = Back. |
| **Tools > Keyboard** | Type on the TV with the phone keyboard, live (backspace and auto-correct included). |
| **Tools > Files** | Browse the TV storage, create folders, rename and delete (long press), save TV files on the phone (`Download/SmartTVRemote`) and send phone files to the **open TV folder**. |
| **Tools > Screen** | See the TV screen and tap or swipe on it. |
| **Tools > Marquee** | Type a text and show it **scrolling full screen on the TV**: speed, text size, text and background colours, direction, repeat or once; play / pause / stop. |
| **Settings** | Language, and light or dark theme. |
| **About** | Version, author and links. |

Automatic connection (finds the TV on the Wi-Fi and reconnects to the last one), ripple and haptic feedback.

### Desktop app (B4J)

| Section | What it does |
|---|---|
| **Remote** | Remote control with keyboard shortcuts (arrows, Enter, Esc, Home, +/-, M, Space) and text input. |
| **Screen** | The TV screen inside the app, controlled like a remote desktop: click = tap, drag = swipe, right click = Back, middle click = Home, wheel = scroll, typing writes on the TV. |
| **Marquee** | Scrolling text full screen on the TV, with a live preview and the same options as on the phone. |
| **Files** | Two panes (computer / TV): transfer with buttons, double-click or drag and drop from the file explorer; new folder, rename, delete. |
| **Apps** | List user or system apps, open, force stop, uninstall, install APKs (button or drag and drop). |
| **Tools** | Smooth mirroring and control with [scrcpy](https://github.com/Genymobile/scrcpy), screenshots (`Pictures/SmartTVRemote`) and screen recording (`Videos/SmartTVRemote`). |
| **About** | Language, theme, app version, author and links. |

The sidebar with the TVs hides after connecting; the TV button at the top right shows it again.
The window fits the screen and the content scales down on small screens.

### Both

- **Languages**: English and Portuguese (pt-PT). The default is the device language; it can be changed in the app.
- **Theme**: light or dark. On the phone the default follows the device; on the computer it is dark.
- **Discovery** of TVs on the Wi-Fi with three methods (port scan, mDNS, SSDP).

## Requirements

### TV

- Android TV / Google TV on the same Wi-Fi network as the phone or computer.
- **ADB over network** enabled on port 5555:
  1. *Settings → Device preferences → About* → click **Build** 7 times to enable *Developer options*.
  2. *Developer options* → enable **USB debugging** / **Network debugging**.
  3. On the first connection the TV asks *"Allow debugging?"* → tick **Always allow** and press **OK**.

  To check from a PC: `adb connect <tv-ip>:5555`.

### Development

| Project | IDE | Libraries (all internal) |
|---|---|---|
| `B4A/SmartTVRemote.b4a` | B4A 13+ (tested with 14.2) | Core, B4XPages, JavaObject, Phone |
| `B4J/SmartTVRemote.b4j` | B4J 10+ (tested with 10.7) | jCore, jFX, B4XPages, JavaObject, jShell |

Optional: [scrcpy](https://github.com/Genymobile/scrcpy) for smooth mirroring on the desktop.

## Getting started

```bash
git clone https://github.com/abdullcadre/Remote_SmarTV.git
```

1. **Phone** — open `B4A/SmartTVRemote.b4a` in B4A and run it on the phone.
2. **Desktop** — open `B4J/SmartTVRemote.b4j` in B4J and run it.

The Android manifest already contains what the app needs:

```
AddPermission(android.permission.INTERNET)                      'ADB and discovery
AddPermission(android.permission.CHANGE_WIFI_MULTICAST_STATE)   'mDNS discovery
SetApplicationAttribute(android:usesCleartextTraffic, "true")   'TV name over plain HTTP (UPnP)
SetApplicationAttribute(android:theme, "@style/RemoteTheme")    'light and dark window, launcher icon
```

## How to use

1. Open the app with the phone / computer on the same Wi-Fi as the TV.
2. The app searches the network. With **one** TV it connects automatically; with several, tap / click the one you want.
3. The first time, accept **"Allow debugging?"** on the TV (tick *Always allow*).
4. Next time the app reconnects to the same TV on its own.

To change TV: phone — tap the TV name at the top of the remote; desktop — the TV button at the top right.

**Marquee**: the scrolling text is a screen of this same Android app (`Marquee.bas`). The first time you press
Play, the phone installs its own app on the TV (all its parts, when it came from Google Play); the desktop installs the APK built by the B4A project
(`B4A/Objects/SmartTVRemote.apk`) or one you choose. After that, the commands only start / update the screen.
Back on the TV remote closes it, and it also appears in the TV launcher as **Letreiro**.

### Fonts

The Marquee uses the dot-matrix font [Doto](https://github.com/oliverlalan/Doto) (Light, Regular, Bold and Black),
by Óliver Lalan. Its licence, the SIL Open Font License 1.1, allows it to be included in the app; the text is in
[`licenses/Doto-OFL.txt`](licenses/Doto-OFL.txt).

**Transfers**: files sent to the TV go to the folder that is open in the TV list. On the desktop,
downloads go to the folder open in the computer pane; on the phone, to `Download/SmartTVRemote`.

## Connection methods

| Method | How it is found | Status |
|---|---|---|
| ADB over network (port 5555) | Port scan of the /24 subnet + mDNS `_adb._tcp` | ✅ Supported |
| Wireless debugging (Android 11+) | mDNS `_adb-tls-connect._tcp` / `_adb-tls-pairing._tcp` | 🔍 Detected — pairing planned |
| Android TV Remote (official protocol, port 6466) | mDNS `_androidtvremote2._tcp` | 🔍 Detected — pairing planned |

Each TV is listed with the services it offers. TVs that only offer a method that needs pairing are shown
greyed out with an explanation.

## Project structure

```
Remote_SmarTV/
├── B4A/SmartTVRemote.b4a     Android project
├── B4J/SmartTVRemote.b4j     Desktop project
├── B4XMainPage.bas           Creates MobileRemote (B4A) or DesktopApp (B4J)
├── MobileRemote.bas          Phone UI
├── Marquee.bas               Full screen scrolling text shown on the TV (B4A activity)
├── MarqueeCommand.bas        Builds the Marquee commands and keeps its settings
├── DesktopApp.bas            Desktop UI
├── AdbClient.bas             ADB client: connection, RSA auth, shell, screenshots, files, APK install
├── TvDiscovery.bas           TV discovery: port scan + mDNS + SSDP
├── TvStateParser.bas         Mute / playback / volume / power from dumpsys
├── RemoteButton.bas          Rounded button with ripple and haptic feedback
├── TvKeys.bas                Android KeyEvent codes
├── Theme.bas                 Light and dark colours, and the choice of the user
├── Lang.bas                  UI texts (en, pt-PT) and language preference
├── AppInfo.bas               Version, author and links (About screens)
├── TvStore.bas               Last TV and settings
├── SystemBars.bas            Colours of the status / navigation bars (Android)
├── licenses/                 Licence of the Marquee font
├── docs/                     Banner, texts and images for Google Play
└── tools/tv-scrcpy.bat       Connect and mirror the TV from a Windows PC
```

All modules live in the repository root and are shared by both projects with relative paths, as in the
standard B4XPages template. `MobileRemote` is only in the B4A project and `DesktopApp` only in the B4J one.

## Reusable modules

### AdbClient

```vb
Private adb As AdbClient
adb.Initialize(Me, "Tv")
adb.Connect("192.168.1.132", adb.DEFAULT_PORT, xui.DefaultFolder) 'the RSA key pair is stored here

Private Sub Tv_Connected
    adb.SendKey(TvKeys.DPAD_RIGHT)
    adb.TypeText("hello world")
    adb.ListFolder("/sdcard/", "home")
End Sub

Private Sub Tv_FolderListed (Tag As String, Folder As AdbFolder)
    For Each e As AdbFileEntry In Folder.Entries
        Log(e.Name & "  " & e.Size)
    Next
End Sub

Private Sub Tv_TransferCompleted (Transfer As AdbTransfer)
    Log(Transfer.Tag & ": " & Transfer.Success)
End Sub
```

| Member | Description |
|---|---|
| `Connect(Host, Port, KeyFolder)` / `Close` / `IsConnected` | Connection and RSA authentication (2048-bit key created on first use). |
| `Shell(Command)` / `SendKey(Code)` / `TypeText(Text)` / `LaunchApp(Package)` | Commands on the TV. |
| `Query(Command, Tag)` | Runs a command; output in `QueryResult`. |
| `CaptureScreen` | PNG screenshot in `Screenshot`. |
| `ListFolder(Path, Tag)` | Folder listing in `FolderListed` (folders first). |
| `Download(RemotePath, OutputStream, Size, Tag)` | TV → stream, with `TransferProgress` / `TransferCompleted`. |
| `Upload(InputStream, Size, RemotePath, Tag)` | Stream → TV. |
| `InstallApk(InputStream, Size, Tag)` | Uploads and runs `pm install -r`. |
| `InstallApks(Paths, Tag)` | Uploads several APK files of one app and installs them together. |
| `MakeFolder` / `DeletePath` / `RenamePath` | File operations (result in `QueryResult`, contains `OK_MARK` on success). |
| `JoinPath`, `ParentPath`, `IsValidName`, `QuoteArg`, `QuoteText` | Helpers. |

Events: `Connected`, `Error (Message)`, `Status (Code)`, `QueryResult (Tag, Output)`, `Screenshot (Png() As Byte)`,
`FolderListed (Tag, Folder As AdbFolder)`, `TransferProgress (Transfer As AdbTransfer)`,
`TransferCompleted (Transfer As AdbTransfer)`.

### TvDiscovery

```vb
discovery.Initialize(Me, "Discovery")
discovery.Scan(5555)

Private Sub Discovery_DeviceFound (Device As TvDevice)
    Log(Device.Name & " " & Device.Ip & " " & Device.Services) 'e.g. "adb:5555,atv:6466"
    If discovery.HasService(Device, discovery.SERVICE_ADB) Then ...
End Sub

Private Sub Discovery_ScanCompleted (Count As Int)
```

### RemoteButton

```vb
Dim b As RemoteButton
b.Initialize(Me, "Key")
b.Create(Parent, 10dip, 10dip, 56dip, 56dip, "home", False).SetIcon(0xE88A, 26)

Private Sub Key_Click (Button As RemoteButton)
    Log(Button.Action)
End Sub
```

`SetIcon`, `SetCaption`, `SetTextColor` and `SetBackground` return the button, so calls can be chained.

### Lang

```vb
Lang.Get("connect")                                  'text in the current language
Lang.Format("connected_to", Array As String(ip))     '{0}, {1}... placeholders
Lang.SetPreference("pt")                             '"auto" = device language
```

## How it works

- **ADB protocol** — `CNXN`, `AUTH`, `OPEN`, `WRTE`, `OKAY`, `CLSE` messages over TCP. The app signs the TV's
  token with its private key; if the TV does not know the key yet, it sends the public key and the TV shows the
  authorization dialog.
- **Keys and text** — `input keyevent <code>` and `input text`.
- **Real state** — one `dumpsys audio | media_session | power` query every 3 s, parsed by `TvStateParser`.
- **Screen** — `exec:screencap -p` returns a PNG; frames are requested one after the other (about 1–3 per second,
  depending on the TV). For smooth video the desktop uses scrcpy.
- **Marquee** — `am start -n com.abdullcadre.smarttvremote/.marquee --es cmd play --es text ...`; the TV screen
  animates `translationX` with an Android `ObjectAnimator` (smooth on TV processors). If the command answers that
  the activity does not exist, the controller installs the APK and sends the command again.
- **Files** — ADB *sync* protocol (`LIST`, `RECV`, `SEND`) with per-stream flow control.
- **Discovery** — parallel TCP connects to port 5555 on the local /24 subnet, mDNS PTR queries and an SSDP
  `M-SEARCH` to read the TV's `<friendlyName>`.

## Colours

The app uses the palette of [LoteDoc](https://github.com/abdullcadre/LoteDoc). Change it in `Theme.bas`.

| Use | Light | Dark |
|---|---|---|
| Main button | `#DE3A1F` | `#DE3A1F` |
| Accent text | `#CF3318` | `#FF7A45` |
| Selected item | `#FFE9E4` | `#42322C` |
| Background | `#F5F5FA` | `#16191D` |
| Cards and buttons | `#FFFFFF` | `#282D33` |
| Text | `#26262B` | `#F5F6F7` |

## B4X notes

- `KeyCodes` and `Power` are reserved in B4A, so the module is `TvKeys` and the key is `POWER_BUTTON`.
- Code module constants cannot be used in `Select Case`; they are compared with `If`.
- `CallSub` passes at most two arguments, so events with more data use types (`AdbFolder`, `AdbTransfer`, `TvDevice`).

## Troubleshooting

| Problem | Solution |
|---|---|
| No TV found | Same Wi-Fi? Network debugging enabled? Try `adb connect <ip>:5555` from a PC. |
| `socket failed: EPERM` | `INTERNET` permission missing from the manifest. |
| Name shows "Android TV" | `usesCleartextTraffic` missing, or the TV has no UPnP service. |
| "The TV refused the authorization" | Accept the dialog on the TV, or revoke the USB debugging authorizations on the TV and try again. |
| A button does nothing | Some TVs ignore certain key codes (e.g. SETUP, SOURCE). Change the code in `TvKeys`. |
| Files: "Permission denied" | Some folders are protected; use `/sdcard/`. |
| Recording does nothing | Some TVs do not include `screenrecord`. |
| scrcpy does not open | Choose the scrcpy folder in *Tools*, or add scrcpy to the PATH. |
| Marquee: "Build the Android project first" (desktop) | Compile `B4A/SmartTVRemote.b4a` once, or choose the APK in the Marquee section. |
| The Screen section is slow | It uses screenshots; use *Smooth video (scrcpy)* for real-time video. |

**Security**: ADB gives full control of the TV. Only enable network debugging on networks you trust and disable it
when you no longer need it.

## Google Play

The app is on [Google Play](https://play.google.com/store/apps/details?id=com.abdullcadre.smarttvremote) since 26 December 2026. The texts, images and answers for the store are in [`docs/google-play.md`](docs/google-play.md).

## Roadmap

- [ ] Pairing for wireless debugging (Android 11+, 6-digit code).
- [ ] Pairing for the official Android TV Remote protocol (port 6466).
- [ ] Choose the download folder on the phone.
- [x] Google Play release.

See [CHANGELOG.md](CHANGELOG.md) for the version history.

## Privacy

The app has no account, no ads and no server: it talks only to the TV, on the local network. The full text is in the [privacy policy](PRIVACY.md).

## Author

Developed by **Abdul Cadre Hassamo**: [abdullcadre.github.io](https://abdullcadre.github.io/).

Suggestions and pull requests are welcome.

## License

[MIT](LICENSE) © 2026 Abdul Cadre
