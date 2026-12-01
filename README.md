# Koto Live — JP -> EN Conversation Studio

A calm, Washi-paper editorial live Japanese-to-English translator for **Windows Desktop**, **Android**, and **Web / iPhone (PWA)** powered by **Vertex AI / Gemini**.

Captures live audio directly from **Zoom, Microsoft Teams, Google Meet, YouTube, Netflix, VLC Movies, and Microphones** via native Windows WASAPI System Audio Loopback — no bots, no virtual cables, no plugins.

---

## Direct Downloads (No Git Clone Needed)

Click any file below directly from GitHub Releases ([View All Releases](https://github.com/shahsudip/koto-live/releases/latest)):

| Platform | Direct Download | How to Install & Run |
| :--- | :--- | :--- |
| **Windows 10/11 Installer (EXE)** | [**KotoLive-Setup.exe**](https://github.com/shahsudip/koto-live/releases/download/v1.0.0/KotoLive-Setup.exe) | Download and double-click **`KotoLive-Setup.exe`** (no admin needed, adds Desktop & Start Menu shortcuts + Windows Uninstall) |
| **Windows Portable (ZIP)** | [KotoLive-Windows-x64.zip](https://github.com/shahsudip/koto-live/releases/download/v1.0.0/KotoLive-Windows-x64.zip) | Optional no-install version: unzip and double-click `koto_live.exe` |
| **Android (APK)** | [**KotoLive-Android.apk**](https://github.com/shahsudip/koto-live/releases/download/v1.0.0/KotoLive-Android.apk) | Download on your Android phone and tap to install |
| **Web / iPhone (PWA)** | [KotoLive-Web-PWA.zip](https://github.com/shahsudip/koto-live/releases/download/v1.0.0/KotoLive-Web-PWA.zip) | Drag & drop onto [Netlify Drop](https://app.netlify.com/drop) for instant HTTPS, then open in **iPhone Safari -> Share -> Add to Home Screen** |

---

## First-Time Setup (30 Seconds)
1. Open **Koto Live** -> go to **Settings**.
2. Paste your **Vertex AI (`AQ...`)** or **Gemini (`AIza...`)** API key.
3. Keep **Use Vertex AI (Google Cloud Credits)** enabled if using a Google Cloud `AQ...` key.
4. Tap **Test Connection** -> **Save Settings**.
5. Go to **Live Studio** — on Windows, **`System Audio (Zoom / Teams / Meet / YouTube / Movies)`** is selected automatically — play any meeting, YouTube video, or movie and click **Start Listening**.

---

## Features
- **Native System Audio Capture (Windows)**: Captures Zoom, Teams, Google Meet, YouTube, movies, and anime directly via Win32 WASAPI Loopback (`wasapi_loopback.cpp`), plus Microphone input.
- **Continuous Same-Speaker Merging**: Consecutive sentences from the same speaker append cleanly in one paragraph; a new row begins only when a different speaker speaks (`Speaker 1`, `Speaker 2`, `Speaker 3`, ...).
- **Washi Editorial Aesthetic**: Warm rice-paper Light mode & Sumi-ink Dark mode, muted traditional speaker inks, clean serif/sans/Japanese typography, and custom Washi hanko (`言`) app icon.
- **Session Archive & Exports**: Auto-saves sessions with AI summaries and 1-click copy for **Bilingual (JP + EN)**, **English Only**, **Japanese Only**, and **SRT** subtitles.
- **Custom Domain Glossary**: Add `Japanese = English` pairs in Settings for technical meetings, YouTube talks, or anime/movie names.
