import java.io.FileInputStream
import java.util.Properties

// Firma de producción: los datos de la clave están en android/key.properties,
// que NO se sube a git (ver documentacion/DESARROLLO.md → "Distribuir").
// Sin ese archivo, la versión release se firma con la clave de depuración
// (sirve para probar, pero no para distribuir).
val propiedadesClave = Properties()
val archivoPropiedadesClave = rootProject.file("key.properties")
if (archivoPropiedadesClave.exists()) {
    FileInputStream(archivoPropiedadesClave).use { propiedadesClave.load(it) }
}

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.korulab.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.korulab.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (archivoPropiedadesClave.exists()) {
            create("produccion") {
                keyAlias = propiedadesClave.getProperty("keyAlias")
                keyPassword = propiedadesClave.getProperty("keyPassword")
                storeFile = file(propiedadesClave.getProperty("storeFile"))
                storePassword = propiedadesClave.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (archivoPropiedadesClave.exists()) {
                signingConfigs.getByName("produccion")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
