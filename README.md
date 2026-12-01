# Koto Live — Multi-Language Live Conversation Studio (`v1.3.0`)

A calm, Washi-paper editorial live conversation translator for **Windows Desktop**, **Android**, and **Web / iPhone (PWA)** powered by **Vertex AI / Gemini** + local **Silero VAD (ONNX)**.

Captures live audio directly from **Zoom, Microsoft Teams, Google Meet, YouTube, Netflix, VLC Movies, and Microphones** via native Windows WASAPI System Audio Loopback — no bots, no virtual cables, no plugins.

---

## Direct Downloads — Always Latest (`v1.3.0`)

No Git clone or GitHub login needed — links always point to the newest release ([All Releases](https://github.com/shahsudip/koto-live-releases/releases/latest)):

| Platform | Direct Download | How to Install & Run |
| :--- | :--- | :--- |
| **Windows 10/11 Installer (EXE)** | [**KotoLive-Setup.exe**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Setup.exe) | Download and double-click **`KotoLive-Setup.exe`** (adds Desktop & Start Menu shortcuts + built-in 1-click Auto-Updater) |
| **Windows Portable (ZIP)** | [KotoLive-Windows-x64.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Windows-x64.zip) | Optional no-install version: unzip and double-click `koto_live.exe` |
| **Android (APK)** | [**KotoLive-Android.apk**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Android.apk) | Download on your Android phone and tap to install |
| **Web / iPhone (PWA)** | [KotoLive-Web-PWA.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Web-PWA.zip) | Drag & drop onto [Netlify Drop](https://app.netlify.com/drop) for HTTPS -> **iPhone Safari -> Share -> Add to Home Screen** |

---

## What's New in `v1.3.0`
- **Local Neural Silero VAD (ONNX)**: Bundled 0.6 MB Silero VAD AI model runs locally on CPU (<1 ms/frame) to separate real human speech from drama background music (BGM), keyboard typing, and room noise — dramatically fewer skipped lines and zero wasted API calls.
- **Faster & More Reliable Live API**: Low-latency `thinkingLevel: LOW` (~1.2s on `gemini-3.5-flash-lite`), 45s timeout, automatic retry, and dialogue-over-BGM prompting.
- **Soft & Distant Voice Capture**: Automatic 12x (+21.5 dB) speech gain normalization + 0.4s overlap on continuous fast speech.
- **Transparent, Draggable Mini-Caption Overlay**: Click **Mini Overlay** to collapse Koto Live into a sleek, Always-on-Top floating box over Zoom, Teams, Google Meet, YouTube, or Movies with an Opacity slider (`40% – 100%`).
- **15+ Popular Languages & Masked API Key Security**: Auto-Detect spoken language + 15 target languages, saved keys stay hidden (`••••••••••••5cXQ`).
