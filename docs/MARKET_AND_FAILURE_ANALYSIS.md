# Koto Live: Technical Failure Audit & Market Position Analysis

- **Project Audited**: Koto Live (`v1.7.0+8`, Flutter / Dart SDK `^3.12.2`)
- **Audit Scope**: Full source code inspection (`lib/`, `android/`, `windows/`, `web/`, `dist/`) + primary-source competitor pricing & capability verification
- **Date**: 2026-12-02

---

## 1. Plain-Language Executive Summary

**Koto Live** is an ambitious, well-structured Flutter prototype for live Japanese-to-English (and 15+ language) transcription, translation, speaker diarization, and meeting archiving. Its strongest engineering differentiator is **native Windows WASAPI system-audio loopback** paired with a **mini caption overlay**, **local Silero VAD**, **WeSpeaker voiceprint clustering**, and **BYOK (Bring Your Own Key) Gemini/Vertex AI translation** ??? allowing a Windows user to caption YouTube videos, movies, or Zoom/Teams calls without inviting a meeting bot and without paying a per-seat SaaS subscription.

However, an honest code-level audit shows that **Koto Live is not yet production- or market-ready** for general users. It fails in five critical areas:

1. **High-latency, sequential REST architecture**: Instead of bidirectional audio streaming (WebSocket / Gemini Live API), it waits for silence (0.65s-0.85s or 10s max), uploads base64 WAV chunks over REST `POST :generateContent`, and in default High-Accuracy Vertex AI mode uploads the same audio **twice sequentially** per utterance. A single slow request stalls the entire queue.
2. **Data loss on network drops, crashes, or 30+ minute meetings**: Failed chunks are permanently discarded after 1 immediate retry (no outbox/retry queue). Uncut audio is buffered in RAM with a hard 30-minute ceiling, and nothing is written to disk until the user taps Stop.
3. **Insecure & fragile storage**: Raw API keys are stored in plaintext inside `SharedPreferences` and sent in URL query strings (`?key=...`). All meeting transcripts are stored as one monolithic JSON string in `SharedPreferences` rather than SQLite/Drift.
4. **Android background death & 129.31 MB APK**: There is no Android Foreground Service (`FOREGROUND_SERVICE_MICROPHONE`), so Android 11+ and OEM battery killers (Huawei EMUI, Xiaomi, Samsung) mute or kill recording on screen lock. Missing ABI splits inflate the universal APK to **129.31 MB**.
5. **High onboarding friction & missing Apple platforms**: Users must create a Google AI Studio or Google Cloud Vertex AI key (with IAM roles) before they can test a single sentence, default model names (`gemini-3.5-flash-lite`, `gemini-3.5-transcribe`) are non-standard for public AI Studio keys, and there are **no iOS or macOS builds** ??? locking out over half of Japan's professional user base.

**Market verdict**: In its current form, Koto Live cannot compete head-to-head with polished SaaS tools (**Notta.ai**, **Otter.ai**, **DeepL Voice**) or built-in platform captions (**Zoom**, **Teams**, **Google Meet**) for mainstream business users. Its clearest winning wedge is **power users, engineers, and bilingual Windows/Android users** who want **bot-free system-audio captioning, custom technical glossaries, zero monthly SaaS rent, and local WAV/SRT/TXT ownership** ??? provided the P0 reliability, security, and streaming latency gaps are fixed first.

---

## 2. Verified Failure Modes in Koto Live

Every failure mode below is verified directly against the current repository source code.

### CRITICAL (Release-Blocking)

#### C1. Chunked Sequential REST Pipeline Causes High Latency & Queue Stalls
- **Code evidence**:
  - [gemini_translator_service.dart](../lib/features/live_session/data/gemini_translator_service.dart#L42-L79) uses synchronous REST `POST :generateContent` with a 45-second timeout and base64-encoded WAV `inlineData` (no WebSocket / Gemini Live bidirectional streaming).
  - [silero_vad_engine_io.dart](../lib/features/live_session/data/silero_vad_engine_io.dart#L38-L45) waits `minSilenceDuration: 0.65` s (or `maxSpeechDuration: 10` s); fallback [audio_recorder_service.dart](../lib/features/live_session/data/audio_recorder_service.dart#L60-L67) waits `silenceSec = 0.85` s.
  - [gemini_translator_service.dart](../lib/features/live_session/data/gemini_translator_service.dart#L232-L379): Because `highAccuracyMode: true` and `useVertexAi: true` are both ON by default in [app_settings.dart](../lib/features/settings/domain/app_settings.dart#L15-L21), every speech chunk runs `_translateTwoStep`: Step 1 uploads base64 WAV to `gemini-3.5-transcribe`, waits for completion, then Step 2 **re-uploads the exact same base64 WAV** to `settings.model` with `thinkingLevel: LOW`.
  - [live_session_notifier.dart](../lib/features/live_session/presentation/live_session_notifier.dart#L323-L387): `_drainQueue()` awaits chunks **strictly one-at-a-time** in a `while` loop. Fast speech causes unbounded queue lag.
- **Hidden code bugs found during audit**:
  - **Dead fallback on HTTP 404**: `_mapHttpError()` ([gemini_translator_service.dart](../lib/features/live_session/data/gemini_translator_service.dart#L170-L176)) maps HTTP 404 to `code: 'model_not_found'`, but `_translateTwoStep()` ([gemini_translator_service.dart](../lib/features/live_session/data/gemini_translator_service.dart#L302-L304)) checks `failure.code == 'http_404'`. As a result, if `gemini-3.5-transcribe` returns 404, fallback to `_translateSingleStep` never executes and every chunk fails.
  - **Unused live context buffer**: `_recentContext` in [live_session_notifier.dart](../lib/features/live_session/presentation/live_session_notifier.dart#L26) is passed to `translateAudioChunk()` on line 341 and cleared on start/clear, but **is never appended to in `_drainQueue()`**. Live translation receives zero rolling conversation context.

#### C2. No Offline Resilience, No Retry Outbox, and Silent Audio Truncation at 30 Minutes
- **Code evidence**:
  - [live_session_notifier.dart](../lib/features/live_session/presentation/live_session_notifier.dart#L328-L352): `_pendingQueue.removeAt(0)` pops each audio chunk before the network call. In [gemini_translator_service.dart](../lib/features/live_session/data/gemini_translator_service.dart#L70-L124), `_postGenerateContent` retries only once immediately (zero backoff). On a brief Wi-Fi/5G drop mid-meeting, `case Err` surfaces an error banner and **permanently discards the spoken audio chunk**.
  - [audio_recorder_service.dart](../lib/features/live_session/data/audio_recorder_service.dart#L252-L253) and [lines 296-298](../lib/features/live_session/data/audio_recorder_service.dart#L296-L298): Uncut PCM16 audio is accumulated entirely in RAM (`BytesBuilder`) with a hard cap of `_maxFullPcmBytes = 16000 * 2 * 60 * 30` (57.6 MB = **30 minutes**). Any meeting longer than 30 minutes silently drops all subsequent raw audio from `original_audio.wav` and from `_enhanceInBackground()`.
  - [live_session_notifier.dart](../lib/features/live_session/presentation/live_session_notifier.dart#L206-L220): Neither turns nor PCM audio are streamed/checkpointed to disk during recording. An app crash or OS kill mid-meeting loses 100% of the meeting.

#### C3. Plaintext API Keys, Query-String Key Leakage, and Monolithic SharedPreferences Storage
- **Code evidence**:
  - [settings_repository.dart](../lib/features/settings/data/settings_repository.dart#L34-L41) and [app_settings.dart](../lib/features/settings/domain/app_settings.dart#L148-L150): `apiKey` is persisted in **plaintext JSON** inside `SharedPreferences` (readable XML on Android, unencrypted file on Windows, `localStorage` on Web). `pubspec.yaml` ([pubspec.yaml](../pubspec.yaml#L30-L47)) does not include `flutter_secure_storage`.
  - [gemini_translator_service.dart](../lib/features/live_session/data/gemini_translator_service.dart#L42-L53): The API key is appended to the URL (`?key=<API_KEY>`) instead of sent in the `x-goog-api-key` HTTP request header, exposing credentials to proxy/network logs.
  - [sessions_repository.dart](../lib/features/sessions/data/sessions_repository.dart#L16-L60): Every saved `MeetingSession` (all turns, JP/EN text, summaries) is serialized into **one single JSON string** under key `koto_live_sessions_v1` in `SharedPreferences`. Every save/delete decodes and re-encodes the entire archive on the main UI isolate. Over dozens of long meetings, this causes startup lag, frame drops, and risk of total archive corruption on interrupted writes.

#### C4. Android Background Recording Killed by OS / OEM Battery Savers
- **Code evidence**:
  - [AndroidManifest.xml](../android/app/src/main/AndroidManifest.xml#L1-L40): Declares `RECORD_AUDIO` and `POST_NOTIFICATIONS`, but declares **zero** `FOREGROUND_SERVICE`, **zero** `FOREGROUND_SERVICE_MICROPHONE`, **zero** `WAKE_LOCK`, and **zero** `<service>` components.
  - [build.gradle.kts](../android/app/build.gradle.kts#L18): Targets modern Android (`compileSdk = 37`), where Android 11+ restricts background microphone access and Android 14+ strictly enforces `foregroundServiceType="microphone"`.
- **Real-world failure**: Locking the phone screen or switching to another app during an in-person meeting causes Android (and especially aggressive OEMs such as Huawei EMUI, Xiaomi HyperOS/MIUI, and Samsung One UI) to silence the mic stream or terminate the process within seconds, destroying the unsaved in-memory session.

---

### HIGH (Major Adoption & UX Blockers)

#### H1. 129.31 MB Universal Android APK (No ABI Splits)
- **Code evidence**:
  - [build.gradle.kts](../android/app/build.gradle.kts#L45-L60): Enables R8 minification (`isMinifyEnabled = true`), but defines **no `splits { abi { ... } }`** block.
  - Measured build artifact: `dist/KotoLive-Android.apk` and `build/app/outputs/flutter-apk/app-release.apk` are both **129.31 MB** (compared to 16.49 MB for `KotoLive-Setup.exe` and 0.61 MB for `assets/models/silero_vad.onnx`).
  - Cause: `sherpa_onnx` (`^2.0.3` in [pubspec.yaml](../pubspec.yaml#L44)) bundles native ONNX Runtime `.so` binaries for all 4 Android ABIs (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`) into one universal APK.

#### H2. High Onboarding & BYOK Friction + Non-Standard Default Model IDs
- **Code evidence**:
  - [app_settings.dart](../lib/features/settings/domain/app_settings.dart#L19-L28): Defaults to `apiKey: ''` and `useVertexAi: true`, requiring a new user to navigate Google Cloud Console, enable `aiplatform.googleapis.com`, and configure IAM role `roles/aiplatform.user` ([api_key_inspector.dart](../lib/features/settings/domain/api_key_inspector.dart#L100-L116)) before recording a single second.
  - [app_settings.dart](../lib/features/settings/domain/app_settings.dart#L53-L58): `supportedModels` lists `gemini-3.5-flash-lite`, `gemini-3.1-flash-lite`, `gemini-4-argon`, and `gemini-4-hydrogen`, while [gemini_translator_service.dart](../lib/features/live_session/data/gemini_translator_service.dart#L275) hardcodes `gemini-3.5-transcribe`. Standard public Google AI Studio (`AIza...`) users cannot use private/preview model IDs and will hit HTTP 404 errors unless valid public model IDs are offered or auto-discovered.
  - Zero free trial / managed proxy mode: Non-technical users abandon apps that require API key creation on launch.

#### H3. Diarization & Audio Capture Limitations (WeSpeaker + Single-Source WASAPI)
- **Code evidence**:
  - **Blocking first-launch GitHub download**: [speaker_voiceprint_io.dart](../lib/features/live_session/data/speaker_voiceprint_io.dart#L16-L49) downloads `wespeaker_en_voxceleb_resnet34_LM.onnx` (>10 MB) from `github.com` synchronously inside `audio.start()` with a 2-minute timeout. On first press of Record, the UI stalls; if offline or behind a corporate firewall blocking GitHub, it silently returns `null` with no user notification.
  - **English-trained voiceprint & short-turn misattribution**: `wespeaker_en_voxceleb_resnet34_LM.onnx` is trained on English VoxCeleb data. In [speaker_voiceprint_io.dart](../lib/features/live_session/data/speaker_voiceprint_io.dart#L18-L19) and [lines 66-69](../lib/features/live_session/data/speaker_voiceprint_io.dart#L66-L69), any segment shorter than 1.0 second (`_minSamplesForEmbedding = 16000`) automatically inherits `_lastSpeaker`. Frequent Japanese backchannels ("hai", "sou desu ne", "naruhodo") under 1.0s are misattributed to the previous speaker. In reverberant single-mic rooms or overlapping speech, a fixed cosine threshold (`0.52`) fragments one person into multiple speaker IDs.
  - **Cannot capture System Audio + Local Mic simultaneously**: [audio_recorder_service.dart](../lib/features/live_session/data/audio_recorder_service.dart#L315-L355) and [wasapi_loopback.cpp](../windows/runner/wasapi_loopback.cpp#L83-L120) treat System Audio Loopback and Microphone as mutually exclusive inputs. On a live Zoom/Teams call, Koto Live can either transcribe the remote participants OR the user's own microphone, never both together.

#### H4. Platform Gaps (No macOS/iOS, Severely Degraded Web PWA)
- **Code evidence**:
  - Project root contains only `android/`, `windows/`, and `web/`. There are **no `ios/`, `macos/`, or `linux/`** runner directories. In Japan, iOS commands roughly half of the mobile market and macOS is dominant among creative/software teams.
  - Web PWA disables almost all core differentiating features via no-op stubs:
    - No Silero neural VAD: [silero_vad_engine_web.dart](../lib/features/live_session/data/silero_vad_engine_web.dart#L6-L14)
    - No WeSpeaker voiceprint diarization: [speaker_voiceprint_web.dart](../lib/features/live_session/data/speaker_voiceprint_web.dart#L4-L10)
    - No WAV/TXT/SRT disk persistence: [session_file_store_web.dart](../lib/core/services/session_file_store_web.dart#L6-L10)
    - No system-audio capture: [audio_recorder_service.dart](../lib/features/live_session/data/audio_recorder_service.dart#L258-L259) restricts loopback strictly to Windows.

---

### MEDIUM (Operational, Security & Polish Issues)

#### M1. Unverified Windows Auto-Updater Executable Download
- **Code evidence**: [app_update_service.dart](../lib/core/services/app_update_service.dart#L136-L156) downloads and launches `.exe` installers directly from GitHub Releases without verifying a SHA-256 checksum or Authenticode code signature.

#### M2. No Audio/Video File Import, Search, or Cross-Device Sync
- **Code evidence**: [live_session_notifier.dart](../lib/features/live_session/presentation/live_session_notifier.dart) only supports live capture. There is no MP3/WAV/MP4 file import, no YouTube URL import, no full-text search across past sessions, and no cloud sync.

#### M3. Minor UI Encoding Defect
- **Code evidence**: [settings_screen.dart](../lib/features/settings/presentation/settings_screen.dart#L167) renders `'Mic: ... ? Storage: ...'` (literal `?` instead of a clean ASCII separator such as `|`).

---

## 3. Market Comparison Matrix (Primary-Source Verified)

All pricing and feature claims below were verified from official product/pricing documentation via web search on 2026-12-02. Where pricing is enterprise/quote-only, it is noted explicitly.

| Product | Primary Pricing (Verified) | JP -> EN Live Translation | Bot-Free System Audio Capture | Speaker Diarization | Offline / Local Mode | Platforms | Primary Source URL |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Koto Live** (Current v1.7) | Free app (BYOK Gemini/Vertex API cost) | Yes (chunked REST, 2-6s+ lag) | Yes (Windows WASAPI; no dual mic+loopback) | Local WeSpeaker + LLM (single-mic limits) | No (VAD/voiceprint local; ASR/translation cloud) | Windows, Android, Web PWA (limited) | Local repo (`pubspec.yaml`) |
| **Notta.ai** | Free (120 min/mo, 3-min/session cap); Pro: USD 13.49/mo monthly or USD 8.17/mo annual (1,800 min/mo); Business: USD 27.99/mo or USD 16.67/mo annual (unlimited); Enterprise: Custom | Yes (strong JP-EN bilingual live transcription & translation, custom vocabulary) | Chrome extension + desktop/meeting bot + mobile | Yes (cloud diarization) | No (cloud-first) | Web, Chrome, iOS, Android | https://www.notta.ai/en/pricing |
| **Otter.ai** | Basic: Free (300 min/mo, 30-min cap); Pro: USD 16.99/mo monthly or USD 8.33/mo annual (1,200 min/mo); Business: USD 30/mo or USD 19.99/mo annual (unlimited); Enterprise: Custom | Japanese transcription supported across plans (UI primarily English; weaker JP->EN live translation focus than Notta/DeepL) | Meeting bot (Zoom/Teams/Meet) + mic | Yes (mature cloud diarization + speaker tagging) | No (cloud-first) | Web, iOS, Android, Chrome | https://otter.ai/pricing |
| **DeepL Voice** | 30 min/user/mo included in paid DeepL Translator plans; Standalone Voice Starter/Business & Enterprise: Contact Sales / region-tiered (API metered ~EUR 1.96/hr STT, ~EUR 3.93/hr S2S; exact standalone USD/EUR quote-only) | Yes (industry-leading JP->EN quality; 40+ subtitle languages, 30 voice-to-voice languages) | Native integration for Teams, Zoom, Meet + desktop/mobile app | Yes (per-participant meeting streams) | No (cloud-first, ISO 27001 / enterprise privacy) | Desktop app, Web, iOS, Android, Teams/Zoom/Meet | https://www.deepl.com/en/products/voice |
| **Zoom Translated Captions** | Included in Business Plus / Enterprise; or USD 5/mo (~USD 50/yr) add-on on Zoom Pro (host license required) | Yes (low-latency native translated captions) | N/A (native inside Zoom calls only) | Native per-participant audio tracks (near-100% accuracy) | No | Zoom Desktop, Web, iOS, Android | https://www.zoom.com/en/pricing/ |
| **Microsoft Teams Premium / Copilot** | Teams Premium: USD 10/user/mo (annual) or Microsoft 365 Copilot license (organizer license required) | Yes (live translated captions + Interpreter agent) | N/A (native inside Teams calls only) | Native per-participant audio tracks | No | Teams Desktop, Web, iOS, Android | https://www.microsoft.com/en-us/microsoft-teams/premium |
| **Google Meet Translated Captions** | Bundled in Google Workspace Business Standard (~USD 14/user/mo) and higher (organizer license required) | Yes (native Gemini-powered translated captions & speech translation) | N/A (native inside Meet calls only) | Native per-participant audio tracks | No | Meet Web, iOS, Android | https://workspace.google.com/pricing |
| **MacWhisper** | Free tier (EUR 0); Pro: EUR 64-65 one-time lifetime license (Gumroad/direct); App Store version: ~USD 6.99/mo or USD 29.99/yr | Local Whisper/Parakeet/Qwen ASR + BYOK LLM translation (OpenAI/Anthropic/Google/Groq) | Yes (auto-detects Zoom/Teams/Meet/Discord on macOS, bot-free) | Yes (local diarization) | Yes (100% local ASR on Apple Silicon) | **macOS only** | https://goodsnooze.gumroad.com/l/macwhisper |
| **Vibe** (`thewh1teagle`) | Free & Open Source (MIT License) | Local Whisper/Parakeet/Nemotron ASR + translate-to-English + Claude/Ollama summaries | Yes (system audio + mic + YouTube/URL + mobile QR) | Yes (local diarization) | Yes (100% local GPU/CPU) | Windows, macOS, Linux | https://github.com/thewh1teagle/vibe |
| **Buzz** (`chidiwilliams`) | Free & Open Source (MIT License) | Local Whisper / whisper.cpp / Faster-Whisper live mic + file translate-to-English | Mic + file + YouTube (no built-in WASAPI loopback UI) | Yes (speech separation + speaker ID) | Yes (100% local CUDA/Vulkan/CoreML) | Windows, macOS, Linux | https://github.com/chidiwilliams/buzz |
| **Google Translate** | Free (consumer app); Cloud API pay-as-you-go | Yes (Conversation Mode + Gemini Live Translate) | No (mic only; no meeting archive/SRT) | Basic 2-person turn-taking | Partial (downloadable offline packs) | iOS, Android, Web | https://translate.google.com/about/ |
| **Apple Translate** | Free (built into iOS/iPadOS/watchOS; advanced live AirPods translation requires Apple Intelligence hardware) | Yes (face-to-face split view + AirPods live translation) | No (no meeting archive/SRT) | Basic 2-person turn-taking | Yes (offline Japanese pack) | iOS, iPadOS, watchOS only | https://www.apple.com/ios/ |
| **Pocketalk** | Hardware (S2 / S2 Plus): USD 199-349 (bundled 2-5 yr eSIM, no monthly fee); Mobile App: ~USD 2.49-2.99/mo or USD 26.49-29.99/yr | Yes (purpose-built for JP-EN + 70-80+ languages) | No (dedicated dual-mic hardware / mobile mic) | No (push-to-talk / 1-on-1) | No (cloud engine over eSIM/Wi-Fi) | Dedicated hardware, iOS, Android | https://www.pocketalk.com/ |

---

## 4. Where Koto Live Wins vs. Where It Loses

### Where Koto Live Wins (Real Differentiators)
1. **Bot-Free Windows System-Audio Captioning + Floating Mini Overlay**: Unlike Notta/Otter (which join calls as visible bots) and Zoom/Teams/Meet (which lock captions inside their own paid apps), Koto Live captures *any* Windows audio (Zoom, Teams, YouTube, NHK news, Japanese movies, local videos) via native WASAPI loopback and renders a clean floating bilingual subtitle overlay.
2. **Zero SaaS Subscription Rent (BYOK Economics)**: Heavy bilingual users who transcribe 40-100 hours/month pay USD 13.49-30.00/mo on Notta/Otter or enterprise quotes on DeepL Voice. With BYOK Gemini Flash-Lite, API costs are a fraction of SaaS seat fees, with zero artificial 3-minute or 90-minute session caps (once the 30-minute RAM cap is fixed).
3. **Domain Technical Glossary + Bilingual Side-by-Side Output**: Built-in custom glossary injection into the LLM prompt handles niche engineering/factory/medical Japanese terms far better than generic consumer translators (Google Translate, Apple Translate, Pocketalk).
4. **Local File Ownership**: Automatically writes `original_audio.wav`, `transcript_bilingual.txt`, `transcript_jp.txt`, `transcript_en.txt`, and `subtitles_en.srt` directly to local disk ??? something cloud SaaS tools gate behind paid tiers.
5. **Cross-Device Potential (Windows + Android)**: MacWhisper is macOS-only; Vibe and Buzz have no native Android app. Koto Live already has a clean Flutter codebase targeting both Windows and Android.

### Where Koto Live Loses Today
1. **Latency vs. Native Streaming**: Zoom, Teams, Meet, DeepL Voice, and Notta stream partial captions in <1 second. Koto Live's VAD-wait + 2-step sequential REST pipeline introduces multi-second lag and stalls during fast dialogue.
2. **Reliability on Mobile & Long Meetings**: No Android Foreground Service (dies on screen lock), 30-minute RAM audio cap, no crash recovery, and silent chunk loss on Wi-Fi hiccups make it untrustworthy for a real 1-hour client meeting.
3. **Zero-Friction Onboarding**: Every major SaaS competitor works in 10 seconds with Google/Apple Sign-In. Koto Live forces users to navigate Google Cloud IAM or AI Studio API keys before hearing a single translation.
4. **Meeting Completeness (Single-Input Capture)**: Because Windows WASAPI loopback cannot mix the user's own microphone with system audio, Koto Live misses half of every online meeting (the user's own voice).
5. **Apple Ecosystem Blind Spot**: Zero support for iOS and macOS excludes a massive portion of Japan's corporate and consumer base.
6. **True Offline Privacy**: Vibe, Buzz, and MacWhisper run 100% offline with zero cloud audio upload. Koto Live still sends all audio to Google servers.

---

## 5. Actionable Roadmap (P0 / P1 / P2) to Become Market-Ready

### P0: Stop Data Loss, Fix Security, & Make Core Live Recording Reliable (Weeks 1-3)
1. **Android Foreground Service (`microphone` type)**:
   - Add `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MICROPHONE`, and `WAKE_LOCK` to [AndroidManifest.xml](../android/app/src/main/AndroidManifest.xml).
   - Run recording inside a persistent notification Foreground Service (`flutter_foreground_task` or native Kotlin `MediaRecorder`/`AudioRecord` service) so screen-lock and Huawei/Xiaomi/Samsung battery managers do not kill active meetings.
2. **Fix Security & Storage Architecture**:
   - Move `apiKey` out of `SharedPreferences` into `flutter_secure_storage` (Android Keystore / Windows Credential Manager / DPAPI).
   - Send API keys via the `x-goog-api-key` HTTP header instead of URL query strings in [gemini_translator_service.dart](../lib/features/live_session/data/gemini_translator_service.dart#L42-L53).
   - Migrate `SessionsRepository` ([sessions_repository.dart](../lib/features/sessions/data/sessions_repository.dart)) from a single `SharedPreferences` JSON blob to **Drift (SQLite)** with FTS5 full-text search and incremental turn writes during recording.
3. **Eliminate Data Loss & 30-Minute Audio Ceiling**:
   - Stream raw PCM16 directly to a temporary `.wav` file on disk during recording instead of RAM `BytesBuilder` ([audio_recorder_service.dart](../lib/features/live_session/data/audio_recorder_service.dart#L252-L253)), removing the 30-minute limit and surviving crashes.
   - Implement a durable **retry outbox** with exponential backoff so failed chunks are re-queued instead of discarded in `_drainQueue()`.
4. **Fix Verified Bugs Immediately**:
   - Fix the dead 404 fallback (`'http_404'` -> `'model_not_found'`) in [gemini_translator_service.dart](../lib/features/live_session/data/gemini_translator_service.dart#L302).
   - Actually populate `_recentContext` inside `_drainQueue()` ([live_session_notifier.dart](../lib/features/live_session/presentation/live_session_notifier.dart#L323-L387)).
   - Default `useVertexAi: false` and include publicly available Google AI Studio model IDs alongside Vertex AI options in [app_settings.dart](../lib/features/settings/domain/app_settings.dart#L19-L58).
   - Enable Android ABI splits (`splits { abi { ... } }`) or ship `.aab` in [build.gradle.kts](../android/app/build.gradle.kts) to drop the APK from **129.31 MB** down to ~35-45 MB per device.

### P1: Close the Latency & Usability Gap (Weeks 4-8)
1. **True Streaming Translation (Gemini Live API / WebSocket)**:
   - Replace chunked REST `POST :generateContent` with bidirectional WebSocket streaming (Gemini Live API) for sub-second partial captions, keeping the batch 2-step pass strictly as an optional post-meeting "Studio Polish" pass.
2. **Dual-Channel Windows Capture (System Audio + Local Mic)**:
   - Upgrade [wasapi_loopback.cpp](../windows/runner/wasapi_loopback.cpp) to capture WASAPI render loopback AND default microphone simultaneously as two tagged streams (`Remote` vs. `You`), solving both half-meeting capture and speaker attribution in online calls.
3. **Non-Blocking Model Management & Diarization Upgrade**:
   - Move WeSpeaker download out of `audio.start()` into an explicit background download with progress UI and SHA-256 verification.
   - Switch to a multilingual speaker embedding model (e.g., `3dspeaker` or `wespeaker_multilingual`) and lower/tune short-turn handling for Japanese backchannels.
4. **Audio/Video File Import**:
   - Allow drag-and-drop MP3/WAV/M4A/MP4 transcription & SRT export to match MacWhisper/Vibe/Notta utility.
5. **Verify Windows Auto-Updater**:
   - Add SHA-256 manifest verification (and Authenticode signing when distributing publicly) to [app_update_service.dart](../lib/core/services/app_update_service.dart).

### P2: Commercialization & Platform Expansion (Months 2-4)
1. **Zero-Friction Onboarding (Managed Free Tier + Optional BYOK)**:
   - Offer a lightweight backend proxy with Google Sign-In giving new users 30-60 free minutes out of the box (no API key setup required), while keeping BYOK as a "Pro / Unlimited" option for power users.
2. **Add Native macOS & iOS Targets**:
   - Enable `macos/` (using ScreenCaptureKit for bot-free system audio loopback) and `ios/` (`AVAudioSession` background audio mode) to unlock the Japanese Apple ecosystem.
3. **Optional 100% Local Offline Engine**:
   - Leverage the already-bundled `sherpa_onnx` runtime to offer an optional on-device Whisper / SenseVoice / Moonshine ASR pack for air-gapped or strictly confidential corporate meetings.
