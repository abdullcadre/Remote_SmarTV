# Smart TV Remote

Wi-Fi remote control and manager for **Android TVs**, built with [B4X](https://www.b4x.com) (B4XPages).
It talks to the TV with **ADB over the network** (port 5555), so it works with TVs that
have no official remote app — for example many HiSilicon-based Android TVs.

- **Phone app (B4A)** — remote, touchpad, keyboard, file transfer and screen mirroring.
- **Desktop app (B4J)** — remote with keyboard shortcuts, file manager, app manager,
  mirroring and control with scrcpy, screenshots and screen recording.

No external libraries for the protocol: ADB, RSA authentication, file transfer and network
discovery are implemented in small, reusable modules with inline Java.

## Features

### Phone (B4A)

- **Automatic connection** — finds TVs on the Wi-Fi and reconnects to the last used TV. No need to type an IP address.
- **Remote** — power, mute, D-pad with OK, numeric keypad, volume, channels, home, back, play/pause, SETUP / SOURCE / EXIT / CH-LIST, YouTube / Netflix / Prime Video.
- **Real state** — mute, play/pause, volume and power icons follow what the TV is doing.
- **Touchpad** — swipe to move, tap for OK, long press for Back.
- **Keyboard** — type on the TV with the phone keyboard, live.
- **Files** — browse the TV storage, save TV files on the phone (`Download/SmartTVRemote`) and send phone files to the TV.
- **Mirror** — see the TV screen (~1 frame/s) and tap or swipe on it.
- Dark UI, ripple and haptic feedback, dark system bars.

### Desktop (B4J)

- **Sidebar** with the TVs found on the network, manual IP and language.
- **Remote** with keyboard shortcuts: arrows = D-pad, Enter = OK, Esc = Back, Home, +/- = volume, M = mute, Space = play/pause. Send text to the TV.
- **Files** — two panes (computer / TV): transfer with buttons, double-click or **drag and drop** from the file explorer. Delete files on the TV.
- **Apps** — list user or system apps, open, force stop, uninstall, **install APKs** (button or drag and drop).
- **Tools** — mirror and control the TV with **scrcpy** (mouse and keyboard work directly in the scrcpy window), screenshots (`Pictures/SmartTVRemote`) and screen recording (`Videos/SmartTVRemote`).

### Both

- **Languages**: English and Portuguese (pt-PT). The default is the device language; it can be changed in the app (phone: TV picker, desktop: sidebar).
- **Discovery**: ADB port scan, mDNS and SSDP — see [Connection methods](#connection-methods).

## Requirements

**TV**

- Android TV / Google TV on the same Wi-Fi network as the phone or computer.
- ADB over network on port 5555. On most TVs:
  1. *Settings → Device preferences → About* → click **Build** 7 times to enable *Developer options*.
  2. *Developer options* → enable **USB debugging** / **Network debugging**.
  3. On the first connection the TV asks *"Allow debugging?"* → choose **Always allow** and **OK**.

  Check from a PC: `adb connect <tv-ip>:5555`.

**Development**

| Project | IDE | Libraries |
|---|---|---|
| `B4A/SmartTVRemote.b4a` | B4A 13+ (tested with 14.2) | Core, B4XPages, JavaObject, Phone |
| `B4J/SmartTVRemote.b4j` | B4J 10+ | jCore, jFX, B4XPages, JavaObject, jShell |

All libraries are internal. For mirroring on the desktop install [scrcpy](https://github.com/Genymobile/scrcpy)
and choose its folder in *Tools* (or add it to the PATH).

## Getting started

```
git clone https://github.com/abdullcadre/Remote_SmarTV.git
```

- **Phone**: open `B4A/SmartTVRemote.b4a` and run on the phone. The app connects automatically when it finds exactly one TV; tap the TV name at the top to change TV.
- **Desktop**: open `B4J/SmartTVRemote.b4j` and run. Click a TV in the sidebar to connect.

The Android manifest already contains what the app needs:

```
AddPermission(android.permission.INTERNET)                       'ADB and discovery
AddPermission(android.permission.CHANGE_WIFI_MULTICAST_STATE)    'mDNS
SetApplicationAttribute(android:usesCleartextTraffic, "true")    'TV name over plain HTTP (UPnP)
CreateResourceFromFile(Macro, Themes.DarkTheme)
```

## Connection methods

| Method | How it is found | Status |
|---|---|---|
| ADB over network (port 5555) | Port scan of the /24 subnet + mDNS `_adb._tcp` | Supported |
| Wireless debugging (Android 11+) | mDNS `_adb-tls-connect._tcp` / `_adb-tls-pairing._tcp` | Detected; pairing with code planned |
| Android TV Remote (official protocol, port 6466) | mDNS `_androidtvremote2._tcp` | Detected; pairing planned |

TVs are listed with the services they offer. TVs that only offer a method that needs pairing
are shown greyed out with an explanation.

## Project structure

```
Remote_SmarTV/
├── B4A/SmartTVRemote.b4a     Android project
├── B4J/SmartTVRemote.b4j     Desktop project
├── B4XMainPage.bas           Creates MobileRemote (B4A) or DesktopApp (B4J)
├── MobileRemote.bas          Phone UI: remote, touchpad, keyboard, files, mirror, TV picker
├── DesktopApp.bas            Desktop UI: sidebar, remote, files, apps, tools
├── AdbClient.bas             ADB client: connection, RSA auth, shell, queries, screenshots, files, APK install
├── TvDiscovery.bas           Finds TVs: port scan + mDNS + SSDP names
├── TvStateParser.bas         Parses mute / playback / volume / power from dumpsys
├── RemoteButton.bas          Rounded button with ripple and haptic feedback
├── TvKeys.bas                Android KeyEvent codes
├── Theme.bas                 Colour palette
├── Lang.bas                  UI texts (en, pt) and language preference
├── TvStore.bas               Last TV and settings
├── SystemBars.bas            Dark status / navigation bars, edge-to-edge insets (Android)
└── tools/tv-scrcpy.bat       Connect and mirror the TV from a Windows PC
```

## Reusable modules

### AdbClient

```vb
Private adb As AdbClient
adb.Initialize(Me, "Tv")
adb.Connect("192.168.1.132", adb.DEFAULT_PORT, xui.DefaultFolder) 'key pair is stored in this folder

Private Sub Tv_Connected
    adb.SendKey(TvKeys.DPAD_RIGHT)
    adb.TypeText("hello world")
    adb.ListFolder("/sdcard/", "home")
End Sub

Private Sub Tv_FolderListed (Tag As String, Folder As AdbFolder)
    For Each e As AdbFileEntry In Folder.Entries
        Log(e.Name & " " & e.Size)
    Next
End Sub

Private Sub Tv_TransferCompleted (Transfer As AdbTransfer)
    Log(Transfer.Tag & ": " & Transfer.Success)
End Sub
```

| Member | Description |
|---|---|
| `Connect(Host, Port, KeyFolder)` / `Close` | Connects and authenticates (RSA 2048 key created on first use). |
| `Shell(Command)` / `SendKey(Code)` / `TypeText(Text)` | Shell commands. |
| `LaunchApp(Package)` | Opens an app (TV launcher first). |
| `Query(Command, Tag)` | Runs a command and returns its output in `QueryResult`. |
| `CaptureScreen` | PNG screenshot in `Screenshot`. |
| `ListFolder(Path, Tag)` | Folder listing in `FolderListed` (folders first). |
| `Download(RemotePath, OutputStream, Size, Tag)` | TV → stream, with `TransferProgress` / `TransferCompleted`. |
| `Upload(InputStream, Size, RemotePath, Tag)` | Stream → TV. |
| `InstallApk(InputStream, Size, Tag)` | Uploads and runs `pm install -r`. |
| `JoinPath`, `ParentPath`, `QuoteArg`, `QuoteText` | Helpers. |

Events: `Connected`, `Error (Message)`, `Status (Code)`, `QueryResult (Tag, Output)`,
`Screenshot (Png() As Byte)`, `FolderListed (Tag, Folder As AdbFolder)`,
`TransferProgress (Transfer As AdbTransfer)`, `TransferCompleted (Transfer As AdbTransfer)`.

File transfer uses the ADB *sync* protocol (`LIST`, `RECV`, `SEND`) with per-stream flow control.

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

### Lang

```vb
Lang.Get("connect")                      'text in the current language
Lang.Format("connected_to", Array As String(ip))
Lang.SetPreference("pt")                  '"auto" = device language
```

## B4X notes (lessons learned)

- `KeyCodes` and `Power` are reserved in B4A — modules and variables use other names (`TvKeys`, `POWER_BUTTON`).
- Code module constants cannot be used in `Select Case`; compare them with `If`.
- `CallSub` passes at most two arguments, so events with more data use types (`AdbFolder`, `AdbTransfer`, `TvDevice`).

## Troubleshooting

| Problem | Solution |
|---|---|
| No TV found | Same Wi-Fi? Network debugging enabled? Try `adb connect <ip>:5555` from a PC. |
| `socket failed: EPERM` | `INTERNET` permission missing from the manifest. |
| Name shows "Android TV" | `usesCleartextTraffic` missing, or the TV has no UPnP service. |
| "The TV refused the authorization" | Accept the dialog on the TV, or revoke USB debugging authorizations on the TV and try again. |
| A button does nothing | Some TVs ignore certain key codes (e.g. SETUP, SOURCE). Change the code in `TvKeys`. |
| Files: "Permission denied" | Some folders are protected; use `/sdcard/`. |
| Recording does nothing | Some TVs do not include `screenrecord`. |
| scrcpy does not open | Choose the scrcpy folder in *Tools*, or add scrcpy to the PATH. |

## Security note

ADB gives full control of the TV. Only enable network debugging on networks you trust,
and disable it when you no longer need it.

## Roadmap

- Pairing for wireless debugging (Android 11+, 6-digit code).
- Pairing for the official Android TV Remote protocol (port 6466).

## License

[MIT](LICENSE) © Abdull Cadre
