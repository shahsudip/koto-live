# Unified Cross-Platform Audio Sources (Mic, System Audio, Meeting Mix) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Unify Microphone, System/Playback Audio, and Meeting Mix (System + Mic) behind one consistent domain model and UI across Windows Desktop, Android, and Web/PWA, with graceful OS capability detection where the platform restricts loopback (Android < 10, iOS Safari).

**Architecture:** Introduce a platform-agnostic `AudioSourceMode` enum (`mic`, `systemAudio`, `meetingMix`) and a pure-Dart `Pcm16AudioMixer` that mixes two 16 kHz mono PCM16 streams with soft-limiting. Reuse the existing `dev.sudip.koto_live/loopback_ctrl` + `dev.sudip.koto_live/loopback_stream` channel contract across both Windows (existing C++ WASAPI loopback) and Android 10+ (new Kotlin `MediaProjection` + `AudioPlaybackCapture` foreground service), and add a Web `getDisplayMedia` + Web Audio `AudioContext` adapter behind a conditional import (`web_loopback_stub.dart` / `web_loopback_web.dart`). Expose the exact same 3-mode source selector on both Desktop and Mobile/Web UIs.

**Tech Stack:** Flutter 3.44 / Dart 3.12, Riverpod 3.x, `record` plugin, Win32 C++ WASAPI (existing), Android Kotlin `MediaProjection` + `AudioPlaybackCapture` (API 29+), `package:web` (`getDisplayMedia` + `AudioContext`), `flutter_test`.

**Spec:** User directive in session (`mic and speaker works differently for pc, phone, web -> make similar for each`).

## Global Constraints

- Output audio format into Silero VAD / `PcmVadChunker` MUST remain 16,000 Hz, mono, signed 16-bit little-endian PCM (`Uint8List`) on all three platforms.
- Android compileSdk remains 36 (`permission_handler: ^12.0.1`); `AudioPlaybackCapture` MUST be guarded by `Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q` (API 29) so Android 7/8/9 devices (such as Huawei `WAS-LX2J`) continue to work with zero crashes and show a clear "Requires Android 10+" hint.
- Web system-audio capture MUST use `package:web` behind conditional import (`if (dart.library.js_interop)`) so `flutter build windows`, `flutter build apk`, and `flutter test` compile cleanly.
- Zero `dart analyze --fatal-infos --fatal-warnings` issues; all existing 18 tests plus new unit/widget tests MUST pass.
- Never commit API keys or `.env` files.

## Review Focus

1. **Android < 10 (`WAS-LX2J` / API 26–28)**: Tapping System Audio or Meeting Mix MUST NOT crash or hang; capability check returns `supportsSystemAudio = false` and UI disables or explains `"Android 10+ required"` while keeping Microphone ready.
2. **User cancels OS screen/tab share prompt (Android `MediaProjection` or Web `getDisplayMedia`)**: `start()` MUST return `Err(AudioCaptureFailure(code: 'capture_cancelled', ...))` cleanly and reset UI to idle instead of staying stuck in `LIVE`.
3. **Web tab shared without checking "Share tab audio"**: `MediaStream.getAudioTracks()` is empty; MUST stop the video track immediately and return a clear actionable error (`"No audio track shared. Check 'Share tab audio' and try again."`).
4. **Clock drift / uneven chunk sizes in `meetingMix` mode**: System loopback (25ms WASAPI / 20ms Android) and Mic (`record` stream) emit different byte lengths at different cadences; `Pcm16AudioMixer` MUST buffer/drain matched frames without memory growth or clipping distortion.
5. **Android 14+ Foreground Service SecurityException**: Starting `MediaProjection` without first calling `startForeground(..., ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)` throws `SecurityException`; the foreground service MUST promote before `getMediaProjection()`.

---

## File Structure

- Create: `lib/features/live_session/data/pcm_audio_mixer.dart` — pure-Dart deterministic 16 kHz PCM16 dual-stream mixer (`Pcm16AudioMixer`) with soft-clipping and bounded ring buffers.
- Create: `lib/features/live_session/data/web_loopback_stub.dart` & `lib/features/live_session/data/web_loopback_web.dart` — conditional-import Web `getDisplayMedia` + `AudioContext` 16 kHz mono PCM16 capture (supports Tab/System Audio + optional Mic mixing).
- Create: `android/app/src/main/kotlin/dev/sudip/koto_live/AudioCaptureService.kt` — Android 10+ Foreground Service (`mediaProjection` + `microphone`) running `AudioPlaybackCapture` -> 16 kHz mono PCM16.
- Modify: `android/app/src/main/kotlin/dev/sudip/koto_live/MainActivity.kt` — register `dev.sudip.koto_live/loopback_ctrl` and `dev.sudip.koto_live/loopback_stream` channels + `MediaProjectionManager` permission result bridge.
- Modify: `android/app/src/main/AndroidManifest.xml` — add `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PROJECTION`, `FOREGROUND_SERVICE_MICROPHONE`, and declare `AudioCaptureService`.
- Modify: `lib/features/live_session/data/audio_recorder_service.dart` — add `AudioSourceMode` (`mic`, `systemAudio`, `meetingMix`), `AudioPlatformCapabilities`, and unify `start(mode:, deviceId:)` across Windows, Android, and Web.
- Modify: `lib/features/live_session/presentation/live_session_state.dart`, `live_session_notifier.dart`, `live_session_screen.dart`, and `recorder_control_bar.dart` — expose the same 3-mode source selector (`Mic` / `System` / `Both`) on Desktop, Mobile, and Web.
- Test: `test/pcm_audio_mixer_test.dart`, `test/live_session_notifier_test.dart`.

---

### Task 1: Pure-Dart `Pcm16AudioMixer` and `AudioSourceMode` Contract

**Files:**
- Create: `lib/features/live_session/data/pcm_audio_mixer.dart`
- Modify: `lib/features/live_session/data/audio_recorder_service.dart:13-56`
- Test: `test/pcm_audio_mixer_test.dart`

**Interfaces:**
- Produces:
  - `enum AudioSourceMode { mic, systemAudio, meetingMix }`
  - `class AudioCapabilities { const AudioCapabilities({required bool supportsMic, required bool supportsSystemAudio, String? systemAudioUnavailableReason}); }`
  - `class Pcm16AudioMixer { Uint8List? pushPrimary(Uint8List pcm16); Uint8List? pushSecondary(Uint8List pcm16); Uint8List? flush(); void reset(); }`

- [ ] **Step 1: Write failing unit tests in `test/pcm_audio_mixer_test.dart`**

```dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:koto_live/features/live_session/data/pcm_audio_mixer.dart';

void main() {
  test('mixes two PCM16 streams with soft-limiting and zero int16 wraparound', () {
    final mixer = Pcm16AudioMixer(frameBytes: 640);
    final a = _constantPcm16(320, 28000);
    final b = _constantPcm16(320, 28000);
    mixer.pushPrimary(a);
    final out = mixer.pushSecondary(b);
    expect(out, isNotNull);
    expect(out!.length, 640);
    final bd = ByteData.sublistView(out);
    final sample = bd.getInt16(0, Endian.little);
    expect(sample, greaterThan(28000));
    expect(sample, lessThanOrEqualTo(32767));
  });

  test('drains primary audio even when secondary stream is silent or lagging', () {
    final mixer = Pcm16AudioMixer(frameBytes: 640, maxLeadBytes: 1280);
    mixer.pushPrimary(_constantPcm16(320, 4000));
    mixer.pushPrimary(_constantPcm16(320, 4000));
    final out = mixer.pushPrimary(_constantPcm16(320, 4000));
    expect(out, isNotNull);
    expect(out!.length, greaterThanOrEqualTo(640));
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/pcm_audio_mixer_test.dart`
Expected: FAIL with missing `pcm_audio_mixer.dart`.

- [ ] **Step 3: Implement `Pcm16AudioMixer` in `lib/features/live_session/data/pcm_audio_mixer.dart` and add `AudioSourceMode` + `AudioCapabilities` to `audio_recorder_service.dart`**

Implement two bounded byte queues (`_primary`, `_secondary`), draining matched `frameBytes` chunks via `((a + b) * 0.75).round().clamp(-32768, 32767)` when both have data, or draining excess primary/secondary bytes when one stream leads by `> maxLeadBytes` so lag never causes unbounded growth or silence deadlock.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/pcm_audio_mixer_test.dart`
Expected: PASS (2/2).

- [ ] **Step 5: Commit**

```bash
git add lib/features/live_session/data/pcm_audio_mixer.dart lib/features/live_session/data/audio_recorder_service.dart test/pcm_audio_mixer_test.dart
git commit -m "feat(audio): add AudioSourceMode, AudioCapabilities, and Pcm16AudioMixer"
```

---

### Task 2: Android 10+ Native System Audio Capture (`AudioPlaybackCapture` + Foreground Service)

**Files:**
- Create: `android/app/src/main/kotlin/dev/sudip/koto_live/AudioCaptureService.kt`
- Modify: `android/app/src/main/kotlin/dev/sudip/koto_live/MainActivity.kt`
- Modify: `android/app/src/main/AndroidManifest.xml`

**Interfaces:**
- Produces (MethodChannel `dev.sudip.koto_live/loopback_ctrl` + EventChannel `dev.sudip.koto_live/loopback_stream` — identical contract to Windows `WasapiLoopbackChannel`):
  - `isAvailable` -> `bool` (`true` on Android 10 / API 29+, `false` on Android < 10)
  - `start` -> `bool` (requests `MediaProjection` consent if needed, promotes `AudioCaptureService` to foreground with `FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION`, streams 16 kHz mono PCM16 `ByteArray` chunks over `loopback_stream`; returns FlutterError `CAPTURE_CANCELLED` if user taps Cancel)
  - `stop` -> `bool` (stops `AudioRecord`, releases `MediaProjection`, stops foreground service)

- [ ] **Step 1: Update `AndroidManifest.xml` with foreground service permissions and service declaration**

Add `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PROJECTION`, `FOREGROUND_SERVICE_MICROPHONE`, and register `.AudioCaptureService` with `android:foregroundServiceType="mediaProjection|microphone"`.

- [ ] **Step 2: Create `AudioCaptureService.kt` (API 29+ guarded)**

Start a minimal persistent notification channel (`"Koto Live Audio Capture"`), call `startForeground(...)` before creating `MediaProjection`, build `AudioPlaybackCaptureConfiguration` (`USAGE_MEDIA`, `USAGE_GAME`, `USAGE_UNKNOWN`), read 16 kHz mono `ENCODING_PCM_16BIT` frames in a worker thread, and post `ByteArray` chunks to the registered EventSink on the main looper.

- [ ] **Step 3: Wire `MainActivity.kt` MethodChannel + `onActivityResult` bridge**

Register `dev.sudip.koto_live/loopback_ctrl` and `dev.sudip.koto_live/loopback_stream`, handle `isAvailable` (`Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q`), launch `MediaProjectionManager.createScreenCaptureIntent()` on `start`, and resolve pending `MethodChannel.Result` in `onActivityResult` (`CAPTURE_CANCELLED` if `resultCode != RESULT_OK`).

- [ ] **Step 4: Verify Android release APK builds cleanly**

Run: `flutter build apk --release`
Expected: `Built build\app\outputs\flutter-apk\app-release.apk` with exit code 0.

- [ ] **Step 5: Commit**

```bash
git add android/app/src/main/AndroidManifest.xml android/app/src/main/kotlin/dev/sudip/koto_live/
git commit -m "feat(android): add Android 10+ AudioPlaybackCapture foreground service on shared loopback channel"
```

---

### Task 3: Web Tab / System Audio Capture (`getDisplayMedia` + Web Audio Resampler)

**Files:**
- Create: `lib/features/live_session/data/web_loopback_stub.dart`
- Create: `lib/features/live_session/data/web_loopback_web.dart`

**Interfaces:**
- Produces:
  - `class WebLoopbackCapture { bool get isSupported; Stream<Uint8List> get pcmStream; Future<Result<void, AudioCaptureFailure>> start(); Future<void> stop(); Future<void> dispose(); }`

- [ ] **Step 1: Create `web_loopback_stub.dart`**

Returns `isSupported = false`, empty stream, and `Err(AudioCaptureFailure(code: 'unsupported', ...))` on non-web platforms.

- [ ] **Step 2: Create `web_loopback_web.dart` using `package:web` + `dart:js_interop`**

Check `window.navigator.mediaDevices` for `getDisplayMedia` (returns `false` on iOS Safari). On `start()`, request `{ video: true, audio: true }`, verify `getAudioTracks().isNotEmpty` (else stop video tracks and return actionable `"Check 'Share tab audio'"` error), connect `MediaStreamAudioSourceNode` -> downsampler to 16 kHz mono PCM16 `Uint8List` emitted on `pcmStream`, and cleanly stop all tracks on `stop()` or when the browser "Stop sharing" button is clicked.

- [ ] **Step 3: Verify Web release build & analyzer**

Run: `dart analyze --fatal-infos --fatal-warnings && flutter build web --release`
Expected: 0 analyzer issues and `Built build\web`.

- [ ] **Step 4: Commit**

```bash
git add lib/features/live_session/data/web_loopback_stub.dart lib/features/live_session/data/web_loopback_web.dart
git commit -m "feat(web): add browser Tab/System Audio capture via getDisplayMedia"
```

---

### Task 4: Unify `RecordAudioCaptureService` Across Mic, System Audio, and Meeting Mix

**Files:**
- Modify: `lib/features/live_session/data/audio_recorder_service.dart`
- Test: `test/live_session_notifier_test.dart`

**Interfaces:**
- Consumes: `Pcm16AudioMixer`, `WebLoopbackCapture`, `dev.sudip.koto_live/loopback_ctrl` + `loopback_stream`
- Produces:
  - `AudioCaptureService.getCapabilities() -> Future<AudioCapabilities>`
  - `AudioCaptureService.start({required AudioSourceMode mode, String? deviceId})`

- [ ] **Step 1: Update `AudioCaptureService` interface and `_FakeAudioCapture` in tests**

Add `Future<AudioCapabilities> getCapabilities()` and `AudioSourceMode mode = AudioSourceMode.mic` to `start(...)`.

- [ ] **Step 2: Implement unified routing in `RecordAudioCaptureService`**

- `getCapabilities()`:
  - Windows: `supportsMic: true, supportsSystemAudio: true`
  - Android: calls `loopback_ctrl.invokeMethod<bool>('isAvailable')`; if `false`, sets `systemAudioUnavailableReason: 'System audio requires Android 10 or newer.'`
  - Web: uses `WebLoopbackCapture.isSupported`; if `false` (iOS Safari), sets `systemAudioUnavailableReason: 'Browser does not support tab audio capture.'`
- `start(mode: ...)`:
  - `AudioSourceMode.mic`: existing `record` stream.
  - `AudioSourceMode.systemAudio`: Windows/Android `loopback_ctrl` + `loopback_stream`, or Web `WebLoopbackCapture`.
  - `AudioSourceMode.meetingMix`: starts BOTH system loopback and `record` mic stream, feeds both into `Pcm16AudioMixer`, and routes mixed 16 kHz PCM16 frames into `_handlePcmBytes`.

- [ ] **Step 3: Run `dart analyze` and `flutter test`**

Run: `dart analyze --fatal-infos --fatal-warnings && flutter test`
Expected: 0 issues, all tests pass.

- [ ] **Step 5: Commit**

```bash
git add lib/features/live_session/data/audio_recorder_service.dart test/live_session_notifier_test.dart
git commit -m "feat(audio): unify Mic, System Audio, and Meeting Mix across Windows, Android, and Web"
```

---

### Task 5: Unified 3-Mode Audio Source Selector in Desktop, Mobile, and Web UI

**Files:**
- Modify: `lib/features/live_session/presentation/live_session_state.dart`
- Modify: `lib/features/live_session/presentation/live_session_notifier.dart`
- Modify: `lib/features/live_session/presentation/live_session_screen.dart`
- Modify: `lib/features/live_session/presentation/widgets/recorder_control_bar.dart`
- Test: `test/live_session_notifier_test.dart`

**Interfaces:**
- Consumes: `AudioSourceMode`, `AudioCapabilities`, `AudioCaptureService.getCapabilities()`, `AudioCaptureService.start(mode:, deviceId:)`
- Produces: `LiveSessionNotifier.setSourceMode(AudioSourceMode mode)`

- [ ] **Step 1: Write failing widget test in `test/live_session_notifier_test.dart`**

Assert that both compact (`390x844`) and desktop (`1024x720`) layouts render the unified `Mic` / `System` / `Both` segmented source control and switch `selectedSourceMode` cleanly without overflow.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/live_session_notifier_test.dart`
Expected: FAIL (source mode selector not present yet).

- [ ] **Step 3: Wire `selectedSourceMode` + `capabilities` into `LiveSessionState`, `LiveSessionNotifier`, and `RecorderControlBar`**

- Default to `AudioSourceMode.systemAudio` on Windows desktop and `AudioSourceMode.mic` on Mobile/Web (auto-falling back to `mic` if `supportsSystemAudio == false`).
- Add a compact 3-segment pill (`Mic` | `System` | `Both`) in BOTH `_DesktopTransportBar` and `_MobileRecorderDock` (disabling `System`/`Both` with a clear tooltip/snackbar when `!capabilities.supportsSystemAudio`).
- Only show the mic hardware device dropdown when `mode != AudioSourceMode.systemAudio` and multiple mics exist.

- [ ] **Step 4: Run full verification suite**

Run: `dart analyze --fatal-infos --fatal-warnings && flutter test`
Expected: 0 issues, all tests pass across compact, medium, and desktop sizes.

- [ ] **Step 5: Commit**

```bash
git add lib/features/live_session/ test/live_session_notifier_test.dart
git commit -m "feat(ui): add unified Mic / System / Both audio source selector across Desktop, Mobile, and Web"
```

---

### Task 6: Release Verification Across All Platforms (`v1.8.0`)

**Files:**
- Modify: `pubspec.yaml`, `installer/koto_live.iss`, `lib/core/app_version.dart`, `test/widget_test.dart`

- [ ] **Step 1: Bump version to `1.8.0+10` and update `whatsNewCurrent`**
- [ ] **Step 2: Run full static & unit/widget verification**

Run: `dart analyze --fatal-infos --fatal-warnings && flutter test`
Expected: 0 issues, all tests pass.

- [ ] **Step 3: Build all 4 release artifacts (Windows Installer, Windows Portable ZIP, Android APK, Web PWA)**
- [ ] **Step 4: Commit, push to `shahsudip/koto-live`, and publish `v1.8.0` on `shahsudip/koto-live-releases`**
