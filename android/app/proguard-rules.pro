# ─────────────────────────────────────────────────────────────
# AccelLearn ProGuard/R8 Rules
# ─────────────────────────────────────────────────────────────

# Flutter
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }

# Firebase
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**

# Google Sign-In
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**

# Supabase / GoTrue / Realtime (OkHttp + Retrofit under the hood)
-dontwarn okhttp3.**
-dontwarn okio.**
-keep class okhttp3.** { *; }
-keep class okio.** { *; }

# WebView
-keep class android.webkit.** { *; }
-keep class com.google.android.gms.ads.** { *; }

# Google Mobile Ads
-keep class com.google.android.gms.ads.identifier.** { *; }

# Hive
-keep class ** extends com.google.protobuf.GeneratedMessageLite { *; }

# Local Auth (biometrics)
-keep class androidx.biometric.** { *; }

# PDF Viewer (Syncfusion)
-keep class com.syncfusion.** { *; }
-dontwarn com.syncfusion.**

# Flutter Secure Storage
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Prevent stripping of annotations used by serialization
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
-keepattributes EnclosingMethod

# Keep enums
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}
