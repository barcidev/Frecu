import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase es opcional: sin google-services.json (fuera de git) la app compila
// sin Crashlytics.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        FileInputStream(keystorePropertiesFile).use { load(it) }
    }
}

android {
    namespace = "com.frecu.frecu"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.frecu.movil"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Id de la app Frecu (Android) en AdMob; -PFRECU_ADMOB_APP_ID=ca-app-pub-…~…
        // lo reemplaza. Los bloques de prueba de debug funcionan con el id real.
        manifestPlaceholders["admobAppId"] =
            (project.findProperty("FRECU_ADMOB_APP_ID") as String?)
                ?: "ca-app-pub-1509452689868973~8047461965"
    }

    signingConfigs {
        // Clave de subida a Google Play, leída de android/key.properties (fuera
        // de git; ver android/key.properties.example).
        if (keystorePropertiesFile.exists()) {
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
            // No se permite firmar release con la clave de depuración: requiere
            // android/key.properties (validado en taskGraph.whenReady).
            signingConfig = signingConfigs.findByName("release")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

val appTaskPrefix = "${project.path}:"
gradle.taskGraph.whenReady {
    val requiresReleaseSigning = allTasks.any { task ->
        task.path.startsWith(appTaskPrefix) &&
            task.name.contains("Release") &&
            (task.name.startsWith("assemble") ||
                task.name.startsWith("bundle") ||
                task.name.startsWith("package") ||
                task.name.startsWith("sign") ||
                task.name.startsWith("install") ||
                task.name.startsWith("publish"))
    }
    if (requiresReleaseSigning && !keystorePropertiesFile.exists()) {
        throw GradleException(
            "Falta android/key.properties para firmar la compilación release. " +
                "Crea android/key.properties a partir de android/key.properties.example.",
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
    // Solo para compilar HotspotNetworkDetector contra la API de WebRTC que ya
    // trae flutter_webrtc (no se empaqueta otra copia). Debe ser la misma
    // versión que declara flutter_webrtc en su android/build.gradle.
    compileOnly("io.github.webrtc-sdk:android:150.7871.04")
    // Sesión de medios para el botón de volumen con la pantalla apagada.
    implementation("androidx.media:media:1.7.0")
}
