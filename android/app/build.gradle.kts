import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val signingFile = file("${System.getProperty("user.home")}/.config/ficshelf/signing.properties")
val releaseKeys = Properties().apply {
    if (signingFile.exists()) signingFile.inputStream().use { load(it) }
}

androidComponents {
    onVariants(selector().withBuildType("release")) {
        it.applicationId.set("io.github.jesus_mmm.ficshelf")
    }
}

android {
    namespace = "com.example.ficshelf"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.example.ficshelf"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        create("distribution") {
            if (signingFile.exists()) {
                storeFile = signingFile.resolveSibling("release.p12")
                storePassword = releaseKeys.getProperty("storePassword")
                keyAlias = "ficshelf"
                keyPassword = storePassword
                storeType = "PKCS12"
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("distribution")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

flutter {
    source = "../.."
}
