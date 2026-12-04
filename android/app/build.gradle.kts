plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// US19: Firebase solo si está google-services.json (el CI lo crea desde el secreto
// GOOGLE_SERVICES_JSON; no va en el repo). Sin él, la app compila igual y no envía reportes.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}

android {
    namespace = "com.wawaqhali.wawa_qhali"
    // 37: lo exige permission_handler. targetSdk y minSdk no cambian.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.wawaqhali.wawa_qhali"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Firma fija para Firebase App Distribution: el CI deja el keystore en WAWA_KEYSTORE
    // (sale de un secreto de GitHub, nunca del repo). Con la misma firma, los probadores
    // actualizan sin desinstalar. Sin esa variable (en local) se firma con la clave de depuración.
    val keystore = System.getenv("WAWA_KEYSTORE")
    signingConfigs {
        if (keystore != null) {
            create("release") {
                storeFile = file(keystore)
                storePassword = System.getenv("WAWA_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("WAWA_KEY_ALIAS")
                keyPassword = System.getenv("WAWA_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (keystore != null) "release" else "debug")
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
