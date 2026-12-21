plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

repositories {
    google()
    mavenCentral()
}

android {
    namespace = "com.abagebrekidansibkets.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.abagebrekidansibkets.app"
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Replace with your production release signingConfig before publishing to Play Store.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    // Required Google Play Services dependencies for Unity LevelPlay SDK
    implementation("com.google.android.gms:play-services-ads-identifier:18.2.0")
    implementation("com.google.android.gms:play-services-appset:16.1.0")

    // Unity LevelPlay Mediation Network Adapters (matching PHP API mediatedNetworks)
    implementation("com.unity3d.ads-mediation:admob-adapter:5.19.0")
    implementation("com.unity3d.ads-mediation:facebook-adapter:5.7.0")
    implementation("com.unity3d.ads-mediation:unityads-adapter:5.17.0")
}

flutter {
    source = "../.."
}
