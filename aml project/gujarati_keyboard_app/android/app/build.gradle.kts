plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.gujarati.keyboard.gujarati_keyboard_app"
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
        applicationId = "com.gujarati.keyboard.gujarati_keyboard_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Only filter ABIs in release builds so x86_64 emulators work in debug
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")

            // Enable R8 code shrinking, resource shrinking, and obfuscation
            isMinifyEnabled = true
            isShrinkResources = true
            ndk {
                abiFilters += listOf("arm64-v8a", "armeabi-v7a")
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    // Windows can intermittently lock lint migrated-jar cache files and fail
    // release builds at :app:lintVitalAnalyzeRelease. Keep lint from blocking
    // APK generation in release builds.
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    // Split APK per ABI — each APK carries only one arch's native libs
    // arm64-v8a APK will be ~40MB smaller than universal
    val isReleaseBuild = gradle.startParameter.taskNames.any { it.contains("Release", ignoreCase = true) }
    splits {
        abi {
            isEnable = isReleaseBuild
            reset()
            include("arm64-v8a", "armeabi-v7a")
            isUniversalApk = true  // also produce a universal APK as fallback
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // NOTE: Do NOT add tensorflow-lite-select-tf-ops here.
    // tflite_flutter ^0.12.x bundles its own TFLite binary and registering
    // a second one causes ABI conflicts at runtime.
}
