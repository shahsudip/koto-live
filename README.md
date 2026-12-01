# Koto Live — Multi-Language Live Conversation Studio (`v1.2.0`)

A calm, Washi-paper editorial live conversation translator for **Windows Desktop**, **Android**, and **Web / iPhone (PWA)** powered by **Vertex AI / Gemini**.

Captures live audio directly from **Zoom, Microsoft Teams, Google Meet, YouTube, Netflix, VLC Movies, and Microphones** via native Windows WASAPI System Audio Loopback — no bots, no virtual cables, no plugins.

---

## Direct Downloads — Always Latest (`v1.2.0`)

No Git clone or GitHub login needed — links always point to the newest release ([All Releases](https://github.com/shahsudip/koto-live-releases/releases/latest)):

| Platform | Direct Download | How to Install & Run |
| :--- | :--- | :--- |
| **Windows 10/11 Installer (EXE)** | [**KotoLive-Setup.exe**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Setup.exe) | Download and double-click **`KotoLive-Setup.exe`** (adds Desktop & Start Menu shortcuts + built-in 1-click Auto-Updater) |
| **Windows Portable (ZIP)** | [KotoLive-Windows-x64.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Windows-x64.zip) | Optional no-install version: unzip and double-click `koto_live.exe` |
| **Android (APK)** | [**KotoLive-Android.apk**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Android.apk) | Download on your Android phone and tap to install |
| **Web / iPhone (PWA)** | [KotoLive-Web-PWA.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Web-PWA.zip) | Drag & drop onto [Netlify Drop](https://app.netlify.com/drop) for HTTPS -> **iPhone Safari -> Share -> Add to Home Screen** |

---

## What's New in `v1.2.0`
- **Soft & Distant Voice Capture**: Adaptive noise-floor VAD + automatic 12x (+21.5 dB) speech gain normalization so quiet/distant meeting speakers are captured and translated clearly without hallucinations.
- **Transparent, Draggable Mini-Caption Overlay**: Click **Mini Overlay** to collapse Koto Live into a sleek, Always-on-Top floating box over Zoom, Teams, Google Meet, YouTube, or Movies with an Opacity slider (`40% – 100%`).
- **15+ Popular Languages**: Auto-Detect spoken language + translate into English, Japanese, Hindi, Nepali, Chinese, Korean, Spanish, French, German, Vietnamese, Thai, Indonesian, Portuguese, Arabic, or Russian.
- **In-App Version & 1-Click Auto-Updater**: Automatically checks `koto-live-releases` for newer versions, displays **What's New**, and installs updates in place.
- **Anti-Hallucination Engine + Continuous Same-Speaker Merging**: Tighter VAD noise gate, deterministic `temperature: 0.0`, and seamless same-speaker paragraph merging.
- **Masked API Key Security**: Saved API keys stay hidden (`••••••••••••5cXQ`) with one-click Replace/Remove.
