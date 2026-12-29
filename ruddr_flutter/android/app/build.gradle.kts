import groovy.json.JsonSlurper
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Ruddr's id, under ruddr.sh as the Mac's is (platform/p3 A), for Google
// Play's listing and the phone's own installs (A377). The namespace and the
// applicationId below write it out again, as Flutter reads both from this
// file's text before a build, where `$ruddrId` would reach it as written.
val ruddrId = "sh.ruddr.app"

// Firebase's settings for the phone's push (calls.md, *A42's answers*), from
// the owner's own project (calls/c1): its google-services.json, read at the
// build and never committed, or the one RUDDR_GOOGLE_SERVICES names. With
// none, the build has no Firebase, and the phone runs without push. Only the
// release build takes them, the one whose id the json lists: a debug or
// profile build runs without push, as one without the json does (A329).
val googleServices = file(
    System.getenv("RUDDR_GOOGLE_SERVICES")
        ?: "${System.getProperty("user.home")}/.config/ruddr/google-services.json",
)

// The upload key, which signs what goes up to Google Play, whose own key
// signs the copies it hands out (Play App Signing; A377): the keystore
// android/upload_key.sh makes, or the one RUDDR_UPLOAD_KEY names, its
// passwords and alias in the .properties beside it under its name, both
// never committed. The release build signs with it, and without it with the
// debug key, saying so; the store's bundle refuses to build without it.
// RUDDR_UPLOAD_KEY names it whole, from /, as upload_key.sh takes it: a
// relative one, read from android/app and not from where it was set, would
// name a key the script never made, so a release build refuses it.
val namedUploadKey = System.getenv("RUDDR_UPLOAD_KEY")
val uploadKeyIsRelative = namedUploadKey != null && !File(namedUploadKey).isAbsolute
val uploadKey = file(
    namedUploadKey ?: "${System.getProperty("user.home")}/.config/ruddr/upload.jks",
)
val uploadProperties = File(uploadKey.parentFile, "${uploadKey.nameWithoutExtension}.properties")
val hasUploadKey = uploadKey.isFile && uploadProperties.isFile

// The resources Firebase starts from on Android, as Google's own Gradle
// plugin writes them: [json]'s project, and its client for [packageName].
// Null when the json has none for it, as one from before the app took
// [packageName] has.
fun firebaseResources(json: File, packageName: String): Map<String, String>? {
    val services = JsonSlurper().parse(json) as Map<*, *>
    val project = services["project_info"] as Map<*, *>
    val client = (services["client"] as List<*>).map { it as Map<*, *> }.firstOrNull {
        val info = it["client_info"] as Map<*, *>
        (info["android_client_info"] as Map<*, *>)["package_name"] == packageName
    } ?: return null
    val key = (client["api_key"] as List<*>).first() as Map<*, *>
    return mapOf(
        "google_app_id" to (client["client_info"] as Map<*, *>)["mobilesdk_app_id"] as String,
        "google_api_key" to key["current_key"] as String,
        "gcm_defaultSenderId" to project["project_number"] as String,
        "project_id" to project["project_id"] as String,
    )
}

val firebase = if (googleServices.isFile) firebaseResources(googleServices, ruddrId) else null

android {
    // The test build's id, never Ruddr's (A329): before its first build,
    // Flutter takes the namespace for the app's id, and an integration test
    // stops and uninstalls that id as it ends. The namespace names only the
    // generated R class: the activity's class stays in the manifest.
    namespace = "sh.ruddr.app.debug"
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
        applicationId = "sh.ruddr.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasUploadKey) {
            create("upload") {
                val upload = Properties().apply { uploadProperties.inputStream().use { load(it) } }
                storeFile = uploadKey
                storePassword = upload.getProperty("storePassword")
                keyAlias = upload.getProperty("keyAlias")
                keyPassword = upload.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        // A debug or profile build, as a test or `flutter run` puts on a
        // phone, is an app of its own beside Ruddr, never in its place
        // (A329): installed over Ruddr, its lower version had Flutter
        // uninstall Ruddr first, its pairing's token and push with it.
        // Flutter's plugin made profile from debug before this block, so
        // each takes the suffix.
        getByName("debug") {
            applicationIdSuffix = ".debug"
        }
        getByName("profile") {
            applicationIdSuffix = ".debug"
        }
        release {
            signingConfig = signingConfigs.findByName("upload") ?: signingConfigs.getByName("debug")
            for ((name, value) in firebase.orEmpty()) {
                resValue("string", name, value)
            }
        }
    }
}

// What a release build goes without, said as it starts, and the store's
// bundle refused before anything builds: Gradle runs under Flutter with
// -q, which shows a quiet line and a failure alone.
gradle.taskGraph.whenReady {
    val names = allTasks.filter { it.project == project }.map { it.name }.toSet()
    if (("assembleRelease" in names || "bundleRelease" in names) && uploadKeyIsRelative) {
        throw GradleException(
            "RUDDR_UPLOAD_KEY names $namedUploadKey, which isn't a whole path: " +
                "name the keystore from /, as android/upload_key.sh takes it.",
        )
    }
    if ("bundleRelease" in names && !hasUploadKey) {
        throw GradleException(
            "Google Play's bundle is signed with the upload key, and there is none at $uploadKey, " +
                "its passwords in $uploadProperties: make it with android/upload_key.sh, " +
                "or name another with RUDDR_UPLOAD_KEY.",
        )
    }
    if ("assembleRelease" in names && !hasUploadKey) {
        logger.quiet(
            "No upload key at $uploadKey, its passwords in $uploadProperties: " +
                "this release build is signed with the debug key.",
        )
    }
    if (("assembleRelease" in names || "bundleRelease" in names) &&
        googleServices.isFile && firebase == null
    ) {
        logger.quiet(
            "$googleServices has no client for $ruddrId: this release build has no push. " +
                "Add $ruddrId to its Firebase project and download the json again.",
        )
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
    // Observe the camera bound by mobile_scanner, with its CameraX version.
    implementation("androidx.camera:camera-lifecycle:1.6.1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
