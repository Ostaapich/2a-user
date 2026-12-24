import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseCredentials = Properties().apply {
    val ciStore = System.getenv("ANDROID_KEYSTORE_FILE")
    if (ciStore != null) {
        setProperty("storeFile", ciStore)
        setProperty("storePassword", System.getenv("KEYSTORE_PASSWORD").orEmpty())
        setProperty("keyAlias", System.getenv("KEY_ALIAS").orEmpty())
        setProperty("keyPassword", System.getenv("KEY_PASSWORD").orEmpty())
    } else {
        val propertiesFile = rootProject.file("key.properties")
        if (propertiesFile.isFile) propertiesFile.inputStream().use { load(it) }
    }
}
val releaseStore = releaseCredentials.getProperty("storeFile")?.takeIf { it.isNotBlank() }?.let { file(it) }
val hasReleaseCredentials = listOf("storePassword", "keyAlias", "keyPassword").all {
    !releaseCredentials.getProperty(it).isNullOrBlank()
}

// Fail only when a release is requested. Gradle sync and debug use the normal debug key.
val verifyReleaseSigning = tasks.register("verifyReleaseSigning") {
    doLast {
        check(hasReleaseCredentials && releaseStore?.isFile == true) {
            "Release signing requires a valid keystore and complete android/key.properties or CI credentials."
        }
    }
}
tasks.matching { it.name.startsWith("pre") && it.name.endsWith("ReleaseBuild") }.configureEach {
    dependsOn(verifyReleaseSigning)
}

android {
    namespace = "com.twoalogistic.user"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlin {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }

    defaultConfig {
        applicationId = "com.twoalogistic.user"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    flavorDimensions += "distribution"
    productFlavors {
        create("direct") {
            dimension = "distribution"
        }
        create("rustore") {
            dimension = "distribution"
        }
    }

    signingConfigs {
        create("release") {
            keyAlias = releaseCredentials.getProperty("keyAlias")
            keyPassword = releaseCredentials.getProperty("keyPassword")
            storeFile = releaseStore
            storePassword = releaseCredentials.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = false
            isShrinkResources = false
            ndk {
                debugSymbolLevel = "SYMBOL_TABLE"
            }
        }
    }

    bundle {
        packaging {
            jniLibs {
                useLegacyPackaging = false
            }
        }
        abi {
            enableSplit = false
        }
    }

    lint {
        checkOnly += setOf()
        disable += setOf("InvalidPackage", "OldTargetApi")
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("com.google.mlkit:text-recognition-chinese:16.0.1")
    implementation("io.appmetrica.analytics:push:4.3.0")
    implementation("io.appmetrica.analytics:push-provider-firebase:4.3.0")
    implementation(platform("com.google.firebase:firebase-bom:35.2.0"))
    implementation("com.google.firebase:firebase-messaging")
}

flutter {
    source = "../.."
}

configurations.all {
    resolutionStrategy {
        force("androidx.core:core:1.15.0")
        force("androidx.core:core-ktx:1.15.0")
    }
}
