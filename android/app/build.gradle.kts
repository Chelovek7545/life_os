import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeyStore = System.getenv("PULSE_ANDROID_KEYSTORE")?.takeIf { it.isNotBlank() }
fun signingSecret(name: String): String =
    System.getenv(name)?.takeIf { it.isNotBlank() }
        ?: throw GradleException("Missing release signing environment variable: $name")

android {
    namespace = "com.pulse.life_os"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.pulse.life_os"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseKeyStore != null) {
            create("release") {
                storeFile = file(releaseKeyStore)
                storePassword = signingSecret("PULSE_ANDROID_STORE_PASSWORD")
                keyAlias = signingSecret("PULSE_ANDROID_KEY_ALIAS")
                keyPassword = signingSecret("PULSE_ANDROID_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Local and trial builds keep working before a release key is configured.
            signingConfig = signingConfigs.getByName(
                if (releaseKeyStore != null) "release" else "debug"
            )
        }
    }
}

flutter {
    source = "../.."
}
