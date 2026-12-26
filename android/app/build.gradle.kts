import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeyStore = System.getenv("PULSE_ANDROID_KEYSTORE")?.takeIf { it.isNotBlank() }
val allowTestSigning = System.getenv("PULSE_ANDROID_TEST_BUILD") == "1"
fun signingSecret(name: String): String =
    System.getenv(name)?.takeIf { it.isNotBlank() }
        ?: throw GradleException("Missing release signing environment variable: $name")

android {
    buildFeatures { buildConfig = true }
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
        buildConfigField("boolean", "PERMANENT_SIGNING", "false")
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
            buildConfigField("boolean", "PERMANENT_SIGNING", (releaseKeyStore != null).toString())
            signingConfig = when {
                releaseKeyStore != null -> signingConfigs.getByName("release")
                allowTestSigning -> signingConfigs.getByName("debug")
                else -> null
            }
        }
    }
}

flutter {
    source = "../.."
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        if (releaseKeyStore == null && !allowTestSigning) {
            throw GradleException("Use tool/ci/build_android_release.ps1 or configure PULSE_ANDROID_KEYSTORE. Test builds require PULSE_ANDROID_TEST_BUILD=1.")
        }
    }
}
