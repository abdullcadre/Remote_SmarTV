# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.0.0] - 2026-12-05

### Added
- ADB over Wi-Fi client with RSA authentication (`AdbClient`).
- Automatic TV discovery: port scan + SSDP friendly names (`TvDiscovery`).
- Auto-connect to the last used TV; TV picker with manual IP.
- Remote: power, mute, D-pad, numeric keypad, volume, channels, home, back, play/pause,
  SETUP / SOURCE / EXIT / CH-LIST and YouTube / Netflix / Prime Video shortcuts.
- Real TV state for mute, play/pause, volume and power (`TvStateParser`).
- Touchpad, phone keyboard input and screen mirroring tabs.
- Reusable `RemoteButton` with ripple and haptic feedback.
- Dark system bars and edge-to-edge support (`SystemBars`).
- English and Portuguese (pt-PT) texts (`Lang`).
