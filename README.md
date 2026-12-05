# Smart TV Remote

A Wi-Fi remote control for **Android TVs**, built with [B4X](https://www.b4x.com) (B4A + B4XPages).
It talks to the TV with **ADB over the network** (port 5555), so it works with TVs that
have no official remote app — for example many HiSilicon-based Android TVs.

No external libraries: the ADB protocol, RSA authentication and network discovery are
implemented in small, reusable modules with inline Java.

## Features

- **Automatic connection** — finds TVs on the local network and connects to the last used TV on startup. No need to type an IP address.
- **TV names** — read from the TV's UPnP/DLNA description (e.g. "Smart TV - Living room").
- **Full remote** — power, mute, D-pad with OK, numeric keypad, volume, channels, home, back, play/pause, SETUP / SOURCE / EXIT / CH-LIST.
- **Real state** — mute, play/pause, volume level and power reflect what the TV is doing (polled every 3 s).
- **Touchpad** — swipe to move, tap for OK, long press for Back.
- **Keyboard** — type on the TV with your phone keyboard, live (backspace and auto-correct included).
- **Screen mirroring** — see the TV screen on the phone (~1 frame/s) and tap or swipe on it to control the TV.
- **App shortcuts** — YouTube, Netflix and Prime Video.
- Dark UI with ripple and haptic feedback, dark system bars, English and Portuguese (pt-PT) texts.

## Requirements

**TV**

- Android TV / Google TV (or any Android device) on the same Wi-Fi network as the phone.
- Network debugging enabled on port 5555. On most TVs:
  1. *Settings → Device preferences → About* → click **Build** 7 times to enable *Developer options*.
  2. *Developer options* → enable **USB debugging** / **Network debugging (ADB over network)**.
  3. On the first connection the TV asks *"Allow debugging?"* → choose **Always allow** and **OK**.

  To check that the TV accepts ADB from a PC: `adb connect <tv-ip>:5555`.

**Development**

- B4A 13+ (tested with 14.2) and B4XPages.
- Libraries: `Core`, `B4XPages`, `JavaObject` (all internal).

## Getting started

1. Clone the repository:
   ```
   git clone https://github.com/abdullcadre/Remote_SmarTV.git
   ```
2. Open `B4A/SmartTVRemote.b4a` in B4A.
3. Connect your phone (USB or B4A Bridge) and run.
4. The app searches the network and connects automatically when it finds exactly one TV.
   If there are several, tap the one you want. Tap the TV name at the top of the remote to change TV at any time.

The manifest already contains what the app needs:

```
AddPermission(android.permission.INTERNET)
SetApplicationAttribute(android:usesCleartextTraffic, "true")   'TV name over plain HTTP
CreateResourceFromFile(Macro, Themes.DarkTheme)
```

## Project structure

```
Remote_SmarTV/
├── B4A/SmartTVRemote.b4a     Android project (main target)
├── B4J/SmartTVRemote.b4j     Desktop project (experimental)
├── B4XMainPage.bas           UI: tabs, remote, touchpad, keyboard, mirror, TV picker
├── AdbClient.bas             ADB client (connection, RSA auth, shell, queries, screenshots)
├── TvDiscovery.bas           Finds TVs: port scan of the /24 subnet + SSDP names
├── TvStateParser.bas         Parses mute / playback / volume / power from dumpsys
├── RemoteButton.bas          Rounded button with ripple and haptic feedback
├── KeyCodes.bas              Android KeyEvent codes
├── Theme.bas                 Colour palette
├── Lang.bas                  UI texts (en, pt)
├── TvStore.bas               Remembers the last TV
└── SystemBars.bas            Dark status / navigation bars, edge-to-edge insets
```

All modules are shared between platforms and referenced with relative paths, as in the
standard B4XPages template.

## Reusable modules

Each module is independent and can be copied to other projects.

### AdbClient

Minimal ADB client over TCP. Only needs `JavaObject`.

```vb
Private adb As AdbClient
adb.Initialize(Me, "Tv")
adb.Connect("192.168.1.132", adb.DEFAULT_PORT, xui.DefaultFolder) 'key pair is stored in this folder

Private Sub Tv_Connected
    adb.SendKey(KeyCodes.DPAD_RIGHT)
    adb.TypeText("hello world")
    adb.LaunchApp("com.google.android.youtube.tv")
    adb.Query("getprop ro.product.model", "model")
End Sub

Private Sub Tv_QueryResult (Tag As String, Output As String)
    Log(Tag & ": " & Output)
End Sub
```

| Member | Description |
|---|---|
| `Connect(Host, Port, KeyFolder)` | Connects and authenticates (RSA 2048 key created on first use). |
| `Close` | Closes the connection. |
| `Shell(Command)` | Runs a shell command (output ignored). |
| `SendKey(KeyCode)` | `input keyevent`. |
| `TypeText(Text)` | `input text` with proper quoting. |
| `LaunchApp(Package)` | Opens an app (TV launcher first). |
| `Query(Command, Tag)` | Runs a command and returns its output in `QueryResult`. |
| `CaptureScreen` | PNG screenshot, returned in `Screenshot`. |
| `IsConnected` | Connection state. |

Events: `Connected`, `Error (Message)`, `Status (Code)`, `QueryResult (Tag, Output)`, `Screenshot (Png() As Byte)`.

### TvDiscovery

```vb
discovery.Initialize(Me, "Discovery")
discovery.Scan(5555)

Private Sub Discovery_DeviceFound (Ip As String, Name As String)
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

## How it works

- **ADB protocol** — messages `CNXN`, `AUTH`, `OPEN`, `WRTE`, `OKAY`, `CLSE` over TCP. The app signs the TV's token with its private key; if the TV does not know the key yet it sends the public key and the TV shows the authorization dialog.
- **Keys** — every button runs `input keyevent <code>` on the TV.
- **State** — one `dumpsys audio | media_session | power` query, parsed by `TvStateParser`.
- **Mirroring** — `exec:screencap -p` returns a PNG; frames are requested one after the other while the Mirror tab is open.
- **Discovery** — parallel TCP connects to port 5555 on the local /24 subnet and an SSDP `M-SEARCH` to read `<friendlyName>`.

## Troubleshooting

| Problem | Solution |
|---|---|
| No TV found | Phone and TV on the same Wi-Fi? Network debugging enabled? Try `adb connect <ip>:5555` from a PC. |
| `socket failed: EPERM` | The `INTERNET` permission is missing from the manifest. |
| Name shows "Android TV" | The `usesCleartextTraffic` attribute is missing, or the TV has no UPnP service. |
| "The TV refused the authorization" | Accept the dialog on the TV, or revoke USB debugging authorizations on the TV and try again. |
| A button does nothing | Some TVs ignore certain key codes (e.g. SETUP, SOURCE). Change the code in `B4XMainPage.BuildRemote` / `KeyCodes`. |
| Icons don't follow the TV state | The `dumpsys` format varies between Android versions — adjust `TvStateParser`. |

## Security note

ADB gives full control of the TV. Only enable network debugging on networks you trust,
and disable it when you no longer need it.

## Platforms

| Platform | Status |
|---|---|
| B4A (Android) | Supported |
| B4J (desktop) | Experimental (no haptics or system bars) |
| B4i (iOS) | Not supported (the template project is kept but not updated) |

## License

[MIT](LICENSE) © Abdull Cadre
