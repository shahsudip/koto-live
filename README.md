![Koto Live — Live AI Translator](docs/images/koto_live_promo_banner.jpg)

# Koto Live — Native Multi-Language Live Studio (`v1.8.1`)

A compact, native **Windows Desktop**, **Android**, and **Web / iPhone (PWA)** live conversation studio powered by **Google Gemini** (AI Studio or Vertex AI; bring your own API key) + local **Silero VAD (ONNX)** + local **WeSpeaker Voiceprints**.

Captures live audio directly from **Zoom, Microsoft Teams, Google Meet, YouTube, Netflix, VLC Movies, and Microphones** via native Windows WASAPI System Audio Loopback — no bots, no virtual cables, no plugins.

---

## Direct Downloads — Always Latest (`v1.8.1`)

No Git clone or GitHub login needed — links always point to the newest release ([All Releases](https://github.com/shahsudip/koto-live-releases/releases/latest)):

| Platform | Direct Download | How to Install & Run |
| :--- | :--- | :--- |
| **Windows 10/11 Installer (EXE)** | [**KotoLive-Setup.exe**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Setup.exe) | Download and double-click **`KotoLive-Setup.exe`** (adds Desktop & Start Menu shortcuts + built-in 1-click Auto-Updater) |
| **Windows Portable (ZIP)** | [KotoLive-Windows-x64.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Windows-x64.zip) | Optional no-install version: unzip and double-click `koto_live.exe` |
| **Android (APK)** | [**KotoLive-Android.apk**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Android.apk) | Download on your Android phone and tap to install |
| **Web / iPhone (PWA)** | [KotoLive-Web-PWA.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Web-PWA.zip) | Drag & drop onto [Netlify Drop](https://app.netlify.com/drop) for HTTPS -> **iPhone Safari -> Share -> Add to Home Screen** |

## Configure your API key

Koto Live does not include a shared API key. Each user needs their own Google key and pays for any usage under that key's quota and billing terms. The app accepts:

- **Google AI Studio Gemini key** (`AIza...`): create one at [aistudio.google.com/apikey](https://aistudio.google.com/apikey). The app detects it and selects AI Studio automatically.
- **Google Vertex AI key** (`AQ...`): use a key configured for Vertex AI in your Google Cloud project. The app detects it and selects Vertex AI.

After launching Koto Live, open **Settings → API Key**, paste your key, and select **Test Connection** before starting a session. Only audio-capable Gemini models available to your account will work. Do not put keys in source code, README files, screenshots, or shared builds. If you have shared a real key publicly, revoke it and create a replacement in the provider console.

---

## What's New in `v1.7.1`
- **Multi-Speaker Diarization Fix**: Tightened WeSpeaker voiceprint threshold (`0.66`), added 2-half multi-speaker split detection, and removed single-speaker prompt bias.
- **Native Mobile App UI & Runtime Permissions**: 3-tab Material 3 `NavigationBar` (`Studio`, `Recordings`, `Settings`), real-time scrolling audio waveform, compact grouped Settings screen, and runtime Android Microphone/Storage permission flow.
- **Native Desktop Utility Layout**: Compact `840x580` default window, 52px toolbar, WASAPI auto-reconnect on headphone/speaker switch, floating Mini-Caption Overlay, slide-over Archive panel, and compact Settings dialog.
- **Instant Start & Smooth Rendering**: Non-blocking background WeSpeaker download and isolated `audioLevel` rebuilds.
