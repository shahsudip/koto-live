![Koto Live — Live AI Translator](docs/images/koto_live_promo_banner.jpg)

# Koto Live — Native Multi-Language Live Studio (`v1.8.0`)

A compact, native **Windows Desktop**, **Android**, and **Web / iPhone (PWA)** live conversation studio powered by **Vertex AI / Gemini** (`gemini-3.5-transcribe` + `gemini-3.5-flash-lite`) + local **Silero VAD (ONNX)** + local **WeSpeaker Voiceprints**.

Captures live audio directly from **Zoom, Microsoft Teams, Google Meet, YouTube, Netflix, VLC Movies, and Microphones** via native Windows WASAPI System Audio Loopback — no bots, no virtual cables, no plugins.

---

## Direct Downloads — Always Latest (`v1.8.0`)

No Git clone or GitHub login needed — links always point to the newest release ([All Releases](https://github.com/shahsudip/koto-live-releases/releases/latest)):

| Platform | Direct Download | How to Install & Run |
| :--- | :--- | :--- |
| **Windows 10/11 Installer (EXE)** | [**KotoLive-Setup.exe**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Setup.exe) | Download and double-click **`KotoLive-Setup.exe`** (adds Desktop & Start Menu shortcuts + built-in 1-click Auto-Updater) |
| **Windows Portable (ZIP)** | [KotoLive-Windows-x64.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Windows-x64.zip) | Optional no-install version: unzip and double-click `koto_live.exe` |
| **Android (APK)** | [**KotoLive-Android.apk**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Android.apk) | Download on your Android phone and tap to install |
| **Web / iPhone (PWA)** | [KotoLive-Web-PWA.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Web-PWA.zip) | Drag & drop onto [Netlify Drop](https://app.netlify.com/drop) for HTTPS -> **iPhone Safari -> Share -> Add to Home Screen** |

---

## What's New in `v1.7.1`
- **Multi-Speaker Diarization Fix**: Tightened WeSpeaker voiceprint threshold (`0.66`), added 2-half multi-speaker split detection, and removed single-speaker prompt bias.
- **Native Mobile App UI & Runtime Permissions**: 3-tab Material 3 `NavigationBar` (`Studio`, `Recordings`, `Settings`), real-time scrolling audio waveform, compact grouped Settings screen, and runtime Android Microphone/Storage permission flow.
- **Native Desktop Utility Layout**: Compact `840x580` default window, 52px toolbar, WASAPI auto-reconnect on headphone/speaker switch, floating Mini-Caption Overlay, slide-over Archive panel, and compact Settings dialog.
- **Instant Start & Smooth Rendering**: Non-blocking background WeSpeaker download and isolated `audioLevel` rebuilds.
