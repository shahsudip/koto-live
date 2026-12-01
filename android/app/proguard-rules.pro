# R8 / ProGuard keep rules for Koto Live (Flutter + JNI / sherpa_onnx / audio capture)
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep native JNI entrypoints for sherpa_onnx and audio recording plugins
-keepclasseswithmembernames class * {
    native <methods>;
}
-keep class com.k2fsa.sherpa.onnx.** { *; }
-keep class com.llfbandit.record.** { *; }
-dontwarn com.google.android.play.core.**

# Flutter deferred components optional Play Core references
-dontwarn com.google.android.play.core.**
