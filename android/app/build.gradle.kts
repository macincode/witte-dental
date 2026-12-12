import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    id("com.google.firebase.firebase-perf")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val rawStoreFile = keystoreProperties.getProperty("storeFile")?.trim().orEmpty()
val resolvedStoreFile = rawStoreFile.takeIf { it.isNotEmpty() }?.let { path ->
    val appRelative = file(path)
    if (appRelative.exists()) appRelative else rootProject.file(path)
}
val rawStorePassword = keystoreProperties.getProperty("storePassword")?.trim().orEmpty()
val rawKeyPassword = keystoreProperties.getProperty("keyPassword")?.trim().orEmpty()
val rawKeyAlias = keystoreProperties.getProperty("keyAlias")?.trim().orEmpty()
val hasReleaseSigning = keystorePropertiesFile.exists() &&
    resolvedStoreFile?.exists() == true &&
    rawKeyAlias.isNotEmpty() &&
    rawStorePassword.isNotEmpty() &&
    rawStorePassword != "REPLACE_WITH_YOUR_PASSWORD" &&
    rawKeyPassword.isNotEmpty() &&
    rawKeyPassword != "REPLACE_WITH_YOUR_PASSWORD"

gradle.taskGraph.whenReady {
    val isReleaseBuild = allTasks.any { task ->
        task.name.contains("Release", ignoreCase = true)
    }
    if (isReleaseBuild && !hasReleaseSigning) {
        throw GradleException(
            "Release signing is not configured. Add a valid android/key.properties and keystore before creating a production build."
        )
    }
}

android {
    namespace = "com.macincode.wittedental"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.macincode.wittedental"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        vectorDrawables.useSupportLibrary = true
    }

    packaging {
        jniLibs {
            useLegacyPackaging = false
        }
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = rawKeyAlias
                keyPassword = rawKeyPassword
                storeFile = resolvedStoreFile
                storePassword = rawStorePassword
            }
        }
    }

    buildTypes {
        debug {
            isDebuggable = true
            isMinifyEnabled = false
            isShrinkResources = false
        }
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            isDebuggable = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                logger.warn("Release keystore not configured or missing; falling back to debug signing.")
                signingConfigs.getByName("debug")
            }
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
}
