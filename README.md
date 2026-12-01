# Koto Live — Multi-Language Live Conversation Studio (`v1.5.0`)

A calm, Washi-paper editorial live conversation translator for **Windows Desktop**, **Android**, and **Web / iPhone (PWA)** powered by **Vertex AI / Gemini** (`gemini-3.5-transcribe` + `gemini-3.5-flash-lite`) + local **Silero VAD (ONNX)** + local **WeSpeaker Voiceprints**.

Captures live audio directly from **Zoom, Microsoft Teams, Google Meet, YouTube, Netflix, VLC Movies, and Microphones** via native Windows WASAPI System Audio Loopback — no bots, no virtual cables, no plugins.

---

## Direct Downloads — Always Latest (`v1.5.0`)

No Git clone or GitHub login needed — links always point to the newest release ([All Releases](https://github.com/shahsudip/koto-live-releases/releases/latest)):

| Platform | Direct Download | How to Install & Run |
| :--- | :--- | :--- |
| **Windows 10/11 Installer (EXE)** | [**KotoLive-Setup.exe**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Setup.exe) | Download and double-click **`KotoLive-Setup.exe`** (adds Desktop & Start Menu shortcuts + built-in 1-click Auto-Updater) |
| **Windows Portable (ZIP)** | [KotoLive-Windows-x64.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Windows-x64.zip) | Optional no-install version: unzip and double-click `koto_live.exe` |
| **Android (APK)** | [**KotoLive-Android.apk**](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Android.apk) | Download on your Android phone and tap to install |
| **Web / iPhone (PWA)** | [KotoLive-Web-PWA.zip](https://github.com/shahsudip/koto-live-releases/releases/latest/download/KotoLive-Web-PWA.zip) | Drag & drop onto [Netlify Drop](https://app.netlify.com/drop) for HTTPS -> **iPhone Safari -> Share -> Add to Home Screen** |

---

## What's New in `v1.5.0` (Multi-Speaker Voiceprints Edition)
- **Local Neural WeSpeaker Voiceprints (ONNX)**: Extracts a mathematical vocal fingerprint for every speaker locally on CPU (~15 ms, auto-cached once on first launch) so `Speaker 1`, `Speaker 2`, `Speaker 3`, `Speaker 4`, ... are remembered accurately across the entire drama or meeting even when speakers leave and return.
- **Audio-Grounded 2-Step High-Accuracy Engine**: Combines `gemini-3.5-transcribe` verbatim dialect hearing with audio-grounded, voiceprint-guided translation.
- **Whisper-Inspired Hallucination Guard + Background Studio Enhancement**: Saves `original_audio.wav`, `.txt`, and `.srt` into `Documents/KotoLive/Sessions/` and enhances the full recording on Stop.
- **Full-Text Search in Saved Sessions** + **Local Silero VAD** + **Transparent Draggable Mini-Caption Overlay** + **15+ Languages**.
