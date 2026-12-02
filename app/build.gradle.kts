plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

android {
    namespace = "com.ngstudio.cometcouriers"
    compileSdk {
        version = release(37)
    }

    defaultConfig {
        applicationId = "com.ngstudio.cometcouriers"
        minSdk = 24
        targetSdk = 37
        versionCode = 1
        versionName = "1.0.0"

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        // Godot's native engine: 64-bit ARM phones only (Play requires 64-bit; keeps the download small).
        ndk { abiFilters += listOf("arm64-v8a") }
    }

    buildTypes {
        debug {
            // Debug only: tapping a locked world offers a mock rewarded ad that unlocks it (docs/MASTER_GAME_PLAN.md §6).
            buildConfigField("boolean", "DEBUG_AD_UNLOCK", "true")
            // Debug only: FPS overlay, autopilot, +coins, jump to tier, reset onboarding.
            buildConfigField("boolean", "DEBUG_TOOLS", "true")
        }
        release {
            buildConfigField("boolean", "DEBUG_AD_UNLOCK", "false")
            buildConfigField("boolean", "DEBUG_TOOLS", "false")
            // Signed with the debug key until the Play upload key is provided (local testing only).
            signingConfig = signingConfigs.getByName("debug")
            optimization {
                enable = true
            }
            proguardFiles("proguard-godot.pro")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
    androidResources {
        noCompress += listOf("pck")
    }
    packaging {
        // Godot's engine library is ~71 MB uncompressed; compressed in the APK it is ~24 MB.
        jniLibs { useLegacyPackaging = true }
    }
    testOptions {
        unitTests.isReturnDefaultValues = true
    }
}

dependencies {
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.ui)
    implementation(libs.androidx.compose.ui.graphics)
    implementation(libs.androidx.compose.ui.tooling.preview)
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.core.splashscreen)
    implementation(libs.androidx.webkit)
    // Godot 4.7.2 draws every 3D scene and runs the gameplay (game/ → assets/godot/courier.pck).
    implementation(libs.godot.lib)
    testImplementation(libs.org.json)
    testImplementation(libs.junit)
    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation(libs.androidx.compose.ui.test.junit4)
    androidTestImplementation(libs.androidx.espresso.core)
    androidTestImplementation(libs.androidx.junit)
    debugImplementation(libs.androidx.compose.ui.test.manifest)
    debugImplementation(libs.androidx.compose.ui.tooling)
}
