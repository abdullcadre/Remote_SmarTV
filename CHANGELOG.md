# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.4.1] - 2026-12-27

### Fixed
- The remote was too small on phones whose screen density is not a whole number, with empty space above and below.
- "prime video" was cut when the phone used a larger font. The text of the remote now grows up to 15%.

### Changed
- The remote no longer shows the IP address of the TV below the buttons; its name is at the top.

## [1.4.0] - 2026-12-26

### Added
- New remote: D-pad in a ring of light, volume and channels in arcs around it, rewind and fast forward.
- Bar with Remote, Touchpad, Tools, Settings and About. Tools opens the keyboard, files, TV screen and marquee.
- The back key of the phone goes back inside the app.
- Light and dark theme, with the palette of LoteDoc. The phone follows the device by default.
- Settings (language and theme) and About pages, in the same layout as LoteDoc and Quotey. On the desktop both are in About.
- New launcher icon (adaptive, Android 8+) and picture for the TV launcher.
- Links to the page of the app, LinkedIn, privacy policy and problem reports.
- Privacy policy, and texts and images for Google Play.

### Changed
- The Marquee uses the font Doto (SIL Open Font License) instead of Dotline, which could not be redistributed.
- The key that opens the TV no longer goes to the backup of Android.

### Fixed
- The Marquee can be installed on the TV when the app comes from Google Play, which delivers it in parts.
- Sending a file from the phone was lost, because the connection closed while the file was being chosen.
- The file list stayed empty after changing the language.
- A button stayed pressed when the page started to scroll.

## [1.3.0] - 2026-12-08

### Added
- **Marquee**: full screen scrolling text on the TV, controlled from the phone (new tab) and the desktop
  (new section with preview): text, speed, size, text and background colours, direction, repeat or once,
  play / pause / stop / close.
- `Marquee` activity (shown on the TV, Android TV launcher entry "Letreiro") and `MarqueeCommand` module.
- Automatic installation of the app on the TV when the Marquee is used for the first time.

### Changed
- Phone: the About screen opens from the TV picker; its tab is now the Marquee.

## [1.2.0] - 2026-12-07

### Added
- About screen on the phone (new tab) and on the desktop (new section): version, author, links and license.
- `AppInfo` module with the version, author and links.
- Desktop: **Screen** section — the TV screen inside the app, controlled with mouse and keyboard
  (click, drag, long press, right click = Back, wheel = scroll, typing).
- File operations on the TV: new folder, rename and delete (phone: long press; desktop: toolbar).
  New folder on the computer pane.

### Changed
- Desktop: the sidebar with the TVs hides after connecting; a TV button at the top right shows it again.
- Desktop: the window fits the screen size and the content scales down on small screens.
- The upload target folder is shown before sending files.

## [1.1.0] - 2026-12-07

### Added
- Desktop app (B4J): sidebar with TVs, remote with keyboard shortcuts, two-pane file manager with drag and drop,
  app manager (open, force stop, uninstall, install APK), scrcpy launcher, screenshots and screen recording.
- Phone: Files tab to browse the TV, save TV files on the phone and send phone files to the TV.
- `AdbClient`: folder listing, download, upload and APK install (ADB sync protocol).
- `TvDiscovery`: mDNS discovery of ADB, wireless debugging and Android TV Remote services.
- Language choice (Automatic / English / Portuguese).

### Changed
- `B4XMainPage` only creates `MobileRemote` (B4A) or `DesktopApp` (B4J).
- `KeyCodes` module renamed to `TvKeys` (B4A already has a `KeyCodes` object).

## [1.0.0] - 2026-12-05

### Added
- ADB over Wi-Fi client with RSA authentication, automatic TV discovery and auto-connect.
- Remote, real TV state, touchpad, phone keyboard and screen mirroring.
- Reusable `RemoteButton`, dark system bars, English and Portuguese texts.
