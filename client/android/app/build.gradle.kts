import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Signature release (Play Store) : android/key.properties, non versionné
//   storeFile=<chemin absolu, pas de ~>/sensibles/sonanca/sonanca-upload.p12  storePassword=…
//   keyAlias=sonanca-upload  keyPassword=…
// Absent : l'APK release se replie sur la clé de debug (CI), mais l'AAB release échoue
// (tâche checkReleaseSigning) plutôt que de produire un bundle non publiable.
val keystoreProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "org.gaosenni.gao_senni"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "org.gaosenni.gao_senni"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26 // NF-01 : Android 8.0 (API 26) et plus
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystoreProperties.containsKey("storeFile")) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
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

// Garde-fou : jamais d'AAB release signé avec la clé de debug
val checkReleaseSigning by tasks.registering {
    doLast {
        if (!keystoreProperties.containsKey("storeFile")) {
            throw GradleException(
                "android/key.properties absent : l'AAB release doit être signé avec la clé d'envoi " +
                    "(~/sensibles/sonanca/pass_infos.properties.txt).",
            )
        }
        val store = file(keystoreProperties.getProperty("storeFile"))
        if (!store.exists()) throw GradleException("Keystore introuvable : $store")
    }
}
tasks.matching { it.name == "bundleRelease" }.configureEach { dependsOn(checkReleaseSigning) }
