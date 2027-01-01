# Custom Gradle Build Template Patch (`android/build/build.gradle`)

When you install the Godot Android Build Template (`Project -> Install Android Build Template...` in Godot 4.4+), apply these settings in `android/build/build.gradle`:

```groovy
android {
    compileSdk 35
    defaultConfig {
        applicationId "com.amazonboatsurfer.game"
        minSdk 24
        targetSdk 35
        versionCode 1
        versionName "1.0.0"
        ndk {
            abiFilters "arm64-v8a", "armeabi-v7a"
        }
    }
    buildTypes {
        release {
            minifyEnabled true
            shrinkResources true
            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'),
                '../../android/proguard-rules.pro'
        }
    }
}

dependencies {
    // Google Mobile Ads (AdMob) + UMP GDPR Consent (via poingstudios/godot-admob-plugin v5.1.0+)
    implementation 'com.google.android.gms:play-services-ads:23.6.0'
    implementation 'com.google.android.ump:user-messaging-platform:3.1.0'

    // Google Play Billing Library v7 (via godot-sdk-integrations/godot-google-play-billing)
    implementation 'com.android.billingclient:billing:7.1.1'

    // Google Play Games Services v2
    implementation 'com.google.android.gms:play-services-games-v2:20.1.2'
}
```
