plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
}

val scummvmRoot = file("../../SCUMMVM")

android {
    namespace = "org.scummvm.scummvm"
    compileSdk = 35

    defaultConfig {
        applicationId = "fr.stephan.mscumm"
        minSdk = 31
        targetSdk = 35
        versionCode = 26040009
        versionName = "1.0.7"

        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".dev"
            isDebuggable = true
        }
        release {
            isMinifyEnabled = false
            isShrinkResources = false
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures {
        compose = true
    }

    sourceSets {
        getByName("main") {
            java.srcDirs(
                "src/main/java",
                File(scummvmRoot, "backends/platform/android")
            )
            res.srcDirs(
                File(scummvmRoot, "dists/android/res"),
                "src/main/res"
            )
            jniLibs.srcDirs("src/main/jniLibs")
            assets.srcDirs("src/main/assets")
        }
    }

    lint {
        abortOnError = false
    }

    androidResources {
        noCompress += listOf("bin", "spm")
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }
}

dependencies {
    implementation("androidx.annotation:annotation:1.9.1")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation(platform("androidx.compose:compose-bom:2025.05.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
}
