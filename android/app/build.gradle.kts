import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma de release: android/key.properties (NUNCA se sube al repo; en CI se crea desde los secretos).
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val tieneFirma = keystorePropertiesFile.exists()
if (tieneFirma) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.opticxit.optimo"
    compileSdk = 37 // lo exige permission_handler; targetSdk sigue en 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.opticxit.optimo"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Dos variantes de la misma app:
    //  - play:   la de Google Play. Sin permiso de internet; se actualiza con Play.
    //  - github: la de GitHub Releases. Con actualizador integrado (internet solo para buscar
    //            y descargar la versión nueva desde GitHub).
    flavorDimensions += "distribucion"
    productFlavors {
        create("play") {
            dimension = "distribucion"
        }
        create("github") {
            dimension = "distribucion"
        }
    }

    signingConfigs {
        if (tieneFirma) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Sin key.properties (compilación local) se firma con la clave de depuración.
            signingConfig = if (tieneFirma) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
    // Shizuku (opcional): permisos de ADB sin PC, solo para borrar la caché de todas las apps.
    implementation("dev.rikka.shizuku:api:13.1.5")
    implementation("dev.rikka.shizuku:provider:13.1.5")
    // FileProvider para entregar el APK descargado al instalador de Android (solo variante github).
    "githubImplementation"("androidx.core:core-ktx:1.13.1")
    // Historial de batería (opcional): una lectura cada 15 minutos, aunque la app esté cerrada.
    implementation("androidx.work:work-runtime-ktx:2.9.1")
}
