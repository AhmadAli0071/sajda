plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.sajda.dataplus"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "28.2.13676358"

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.sajda.dataplus"
        // google_mobile_ads 9.x requires Android 7.0 (API 24)+.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        ndk {
            abiFilters += listOf("arm64-v8a", "armeabi-v7a")
        }
    }

    signingConfigs {
        val keyProps = mutableMapOf<String, String>()
        val keyFile = rootProject.file("key.properties")
        if (keyFile.exists()) {
            keyFile.readLines().forEach { line ->
                val trimmed = line.trim()
                if (trimmed.isNotEmpty() && !trimmed.startsWith("#")) {
                    val parts = trimmed.split("=", limit = 2)
                    if (parts.size == 2) {
                        keyProps[parts[0].trim()] = parts[1].trim()
                    }
                }
            }
        }
        create("release") {
            val storeFilePath = keyProps["storeFile"]
            if (!storeFilePath.isNullOrBlank()) {
                storeFile = file(storeFilePath)
            }
            storePassword = keyProps["storePassword"]
            keyAlias = keyProps["keyAlias"]
            keyPassword = keyProps["keyPassword"]
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("androidx.core:core:1.17.0")
    // Ads: AdMob mediation + Meta Audience Network are provided entirely by
    // the Flutter `google_mobile_ads` + `gma_mediation_meta` plugins, which
    // pull the correct native Google Mobile Ads SDK, Meta Audience Network
    // SDK, and mediation adapter versions transitively. Do NOT add the
    // Meta SDK or adapter manually here — that causes version conflicts.
    implementation("androidx.annotation:annotation:1.9.1")
    implementation("androidx.browser:browser:1.9.0")
}


