# Flutter-generated rules are automatically merged from the Flutter Gradle plugin.
# Keep this file minimal; add rules only when a specific plugin breaks after R8.

# just_audio / audio_session: preserve classes referenced via reflection.
-keep class com.google.android.exoplayer2.** { *; }
-dontwarn com.google.android.exoplayer2.**

# youtube_player_flutter removed; keep webview rules for any remaining web content.
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
-dontwarn okhttp3.**
-dontwarn okio.**

# General: keep resource shrinker safe for dynamically loaded assets.
-keepattributes *Annotation*

-keep class androidx.core.view.WindowCompat {
    public static void enableEdgeToEdge(android.view.Window);
}

# ── Ads: AdMob + Meta Audience Network mediation (minify/R8 enabled) ──
# Google Mobile Ads SDK
-keep class com.google.android.gms.ads.** { *; }
-dontwarn com.google.android.gms.ads.**
# Meta Audience Network SDK + AdMob mediation adapter
-keep class com.facebook.ads.** { *; }
-dontwarn com.facebook.ads.**
# Flutter google_mobile_ads plugin
-keep class io.flutter.plugins.googlemobileads.** { *; }
-dontwarn io.flutter.plugins.googlemobileads.**
