# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.1.0] - 2026-12-07

### Added
- Desktop app (B4J) with its own interface: sidebar with TVs, remote with keyboard shortcuts,
  file manager (two panes, drag and drop), app manager (open, force stop, uninstall, install APK),
  scrcpy launcher for mirroring and mouse / keyboard control, screenshots and screen recording.
- Phone: Files tab to browse the TV, save TV files on the phone and send phone files to the TV.
- `AdbClient`: folder listing, download, upload and APK install (ADB sync protocol with
  per-stream flow control).
- `TvDiscovery`: mDNS discovery of ADB, wireless debugging and Android TV Remote services;
  devices report their services (`TvDevice.Services`).
- Language choice (Automatic / English / Portuguese), saved in the settings.

### Changed
- `B4XMainPage` now only creates `MobileRemote` (B4A) or `DesktopApp` (B4J).
- `KeyCodes` module renamed to `TvKeys` (B4A already has a `KeyCodes` object).
- Events with more than two values use types (`AdbFolder`, `AdbTransfer`, `TvDevice`).

## [1.0.0] - 2026-12-05

### Added
- ADB over Wi-Fi client with RSA authentication (`AdbClient`).
- Automatic TV discovery: port scan + SSDP friendly names (`TvDiscovery`).
- Auto-connect to the last used TV; TV picker with manual IP.
- Remote, real TV state, touchpad, phone keyboard and screen mirroring.
- Reusable `RemoteButton`, dark system bars, English and Portuguese texts.
