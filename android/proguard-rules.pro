# ProGuard / R8 Keep Rules for Amazon Boat Surfer (Godot 4.4 + AdMob + UMP + Play Billing + Play Games)

# Godot Engine Java/JNI bridge
-keep class org.godotengine.godot.** { *; }
-keep class com.godot.game.** { *; }
-keepclassmembers class * extends org.godotengine.godot.plugin.GodotPlugin {
    public *;
}

# Google Mobile Ads SDK (AdMob) & UMP Consent
-keep public class com.google.android.gms.ads.** { public *; }
-keep public class com.google.android.ads.** { public *; }
-keep class com.google.android.ump.** { *; }
-keep class com.poingstudios.godot.admob.** { *; }
-dontwarn com.google.android.gms.ads.**

# Google Play Billing Library v6+/v7+
-keep class com.android.billingclient.** { *; }
-keep class org.godotengine.plugin.googleplaybilling.** { *; }
-keep class com.google.android.gms.internal.play_billing.** { *; }

# Google Play Games Services v2
-keep class com.google.android.gms.games.** { *; }
-keep class com.google.android.gms.common.** { *; }

# Preserve annotations & native methods required for JNI reflection
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keepclasseswithmembernames class * {
    native <methods>;
}
