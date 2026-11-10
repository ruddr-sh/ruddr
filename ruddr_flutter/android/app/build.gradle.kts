import groovy.json.JsonSlurper

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase's settings for the phone's push (calls.md, *A42's answers*), from
// the owner's own project (calls/c1): its google-services.json, read at the
// build and never committed, or the one RUDDR_GOOGLE_SERVICES names. With
// none, the build has no Firebase, and the phone runs without push.
val googleServices = file(
    System.getenv("RUDDR_GOOGLE_SERVICES")
        ?: "${System.getProperty("user.home")}/.config/ruddr/google-services.json",
)

// The resources Firebase starts from on Android, as Google's own Gradle
// plugin writes them: [json]'s project, and its client for [packageName].
fun firebaseResources(json: File, packageName: String): Map<String, String> {
    val services = JsonSlurper().parse(json) as Map<*, *>
    val project = services["project_info"] as Map<*, *>
    val client = (services["client"] as List<*>).map { it as Map<*, *> }.firstOrNull {
        val info = it["client_info"] as Map<*, *>
        (info["android_client_info"] as Map<*, *>)["package_name"] == packageName
    } ?: error("$json has no client for $packageName")
    val key = (client["api_key"] as List<*>).first() as Map<*, *>
    return mapOf(
        "google_app_id" to (client["client_info"] as Map<*, *>)["mobilesdk_app_id"] as String,
        "google_api_key" to key["current_key"] as String,
        "gcm_defaultSenderId" to project["project_number"] as String,
        "project_id" to project["project_id"] as String,
    )
}

android {
    namespace = "io.github.marcelomendoncasoares.ruddr"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications reads java.time on every Android.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        resValues = true
    }

    defaultConfig {
        applicationId = "io.github.marcelomendoncasoares.ruddr"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        if (googleServices.isFile) {
            for ((name, value) in firebaseResources(googleServices, applicationId!!)) {
                resValue("string", name, value)
            }
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
