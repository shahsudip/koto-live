# Koto Live — Native Multi-Language Live Studio (`v1.6.0`)

A compact, native **Windows Desktop**, **Android**, and **Web / iPhone (PWA)** live conversation studio powered by **Vertex AI / Gemini** (`gemini-3.5-transcribe` + `gemini-3.5-flash-lite`) + local **Silero VAD (ONNX)** + local **WeSpeaker Voiceprints**.

Captures live audio directly from **Zoom, Microsoft Teams, Google Meet, YouTube, Netflix, VLC Movies, and Microphones** via native Windows WASAPI System Audio Loopback — no bots, no virtual cables, no plugins.

---

## Direct Downloads — Always Latest (`v1.6.0`)

No Git clone or GitHub login needed — links always point to the newest release ([All Releases](https://github.com/shahsudip/koto-live-releases/releases/latest)):

| Platform | Direct Download | How to Install & Run |
| :--- | :--- | :--- |
| **Windows 10/11 Installer (EXE)** | [**KotoLive-Setup.exe**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Setup.exe) | Download and double-click **`KotoLive-Setup.exe`** (adds Desktop & Start Menu shortcuts + built-in 1-click Auto-Updater) |
| **Windows Portable (ZIP)** | [KotoLive-Windows-x64.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Windows-x64.zip) | Optional no-install version: unzip and double-click `koto_live.exe` |
| **Android (APK)** | [**KotoLive-Android.apk**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Android.apk) | Download on your Android phone and tap to install |
| **Web / iPhone (PWA)** | [KotoLive-Web-PWA.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Web-PWA.zip) | Drag & drop onto [Netlify Drop](https://app.netlify.com/drop) for HTTPS -> **iPhone Safari -> Share -> Add to Home Screen** |

---

## What's New in `v1.6.0` (Native Desktop & Mobile UI Redesign)
- **Native Desktop Utility Layout**: Removed the webpage sidebar completely — compact `840x580` default window, 52px native toolbar, tactile transport dock with segmented VU meter, slide-over Archive panel, and native Settings dialog.
- **Pixel-Recorder Mobile Dock**: Full-bleed live transcript canvas with a centered 66px circular vermilion Record/Stop button and native modal bottom sheets for Sessions & Settings.
- **Local Neural WeSpeaker Voiceprints + Silero VAD**: Remembers `Speaker 1..10+` by voice across scenes/meetings while filtering BGM and noise.
- **Audio-Grounded 2-Step High-Accuracy Engine**: `gemini-3.5-transcribe` verbatim dialect hearing + `gemini-3.5-flash-lite` contextual translation + full original `.wav` recording & Background Studio Enhancement.
