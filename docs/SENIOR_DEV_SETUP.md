# Senior Android, iOS & Flutter Developer Setup — Koto Live

## 1. Agentic Hot Reload (Flutter 3.44+ / Dart 3.12+)
This repo includes `.vscode/mcp.json` and `.vscode/settings.json` wired to `dart mcp-server` with autosave + hot-reload-on-save:
- **VS Code / Antigravity / Cursor**: Opens automatically using `.vscode/mcp.json` (`dart mcp-server`).
- **Android Studio**: Enable **Settings → Languages & Frameworks → Flutter → Perform hot reload on save** and **Settings → Tools → Actions on Save → Configure autosave options → Save files if the IDE is idle (1s)**.

## 2. Automated Local & CI Builds
- **Local quality gate + APK build**:
  ```powershell
  .\tool\auto_build.ps1            # format + analyze --fatal-infos + test + debug APK
  .\tool\auto_build.ps1 -Release   # obfuscated release APK + archived symbols
  .\tool\auto_build.ps1 -Watch     # auto-analyze & test on every .dart save
  ```
- **GitHub Actions (`.github/workflows/ci.yml`)**: Automatically verifies formatting, static analysis (`--fatal-infos`), randomized unit/widget tests, Android APK + AAB (with `--obfuscate --split-debug-info`), Windows release, and unsigned iOS builds when `ios/` is present.

## 3. Android Production Checklist
- **Predictive Back**: Enabled via `android:enableOnBackInvokedCallback="true"` in `android/app/src/main/AndroidManifest.xml`.
- **Edge-to-Edge**: Enabled via `SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)` with theme-synced `SystemUiOverlayStyle`.
- **R8 Shrinking & JNI Safety**: `isMinifyEnabled = true` + `isShrinkResources = true` with `android/app/proguard-rules.pro` keeping `sherpa_onnx` and `record` native bridges.
- **Release Signing**: Create `android/key.properties` (never commit to git) with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`. Without it, `build.gradle.kts` safely falls back to debug signing for local testing.

## 4. Enabling iOS Target
The `ios/` folder is not currently generated in this workspace. On macOS (or Windows before building on macOS CI), generate it cleanly:
```bash
flutter create --platforms=ios --org dev.sudip .
```
Then add the following required entries to `ios/Runner/Info.plist`:
```xml
<key>NSMicrophoneUsageDescription</key>
<string>Koto Live listens to meetings and conversations to transcribe and translate speech in real time.</string>
<key>UIBackgroundModes</key>
<array>
  <string>audio</string>
</array>
```
And add `ios/Runner/PrivacyInfo.xcprivacy` declaring `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`) for `shared_preferences`.
