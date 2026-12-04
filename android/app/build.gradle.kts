import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeystoreProperties = keystorePropertiesFile.exists()
if (hasKeystoreProperties) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// One setting decides whether a build may read bank SMS. It switches on both the
// Dart feature and the READ_SMS permission. Debug builds (flutter run) read SMS
// unless told not to; release builds do only when asked:
//   flutter build appbundle --dart-define=FINZO_SMS=true
// The same default is in lib/features/sms_import/services/sms_auto_read.dart.
val dartDefines = (project.findProperty("dart-defines") as String?).orEmpty()
    .split(",")
    .filter { it.isNotEmpty() }
    .map { String(Base64.getDecoder().decode(it)) }
val smsSetting = dartDefines
    .lastOrNull { it.startsWith("FINZO_SMS=") }
    ?.substringAfter("=")

androidComponents {
    onVariants { variant ->
        val readsSms = smsSetting?.let { it == "true" } ?: (variant.buildType == "debug")
        variant.sources.manifests.addStaticManifestFile(
            if (readsSms) "src/sms/AndroidManifest.xml" else "src/nosms/AndroidManifest.xml"
        )
    }
}

android {
    namespace = "com.fynux.finzo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.fynux.finzo"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasKeystoreProperties) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = if (hasKeystoreProperties) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // R8/ProGuard: shrinks code, obfuscates, and produces mapping file for crash reports
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
    // Required by Flutter deferred components without using deprecated Play Core.
    implementation("com.google.android.play:feature-delivery:2.1.0")
    // Provides com.google.android.play.core.tasks.* used by Flutter.
    implementation("com.google.android.play:core-common:2.0.3")
}
