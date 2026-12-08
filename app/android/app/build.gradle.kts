plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    signingConfigs {
        getByName("debug") {
            // Sabit anahtar: her derleme aynı imzayı taşır, yeni APK eskisinin üstüne kurulabilir.
            storeFile = file("../../android-config/debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        // Gerçek yayın anahtarı yalnızca CI'da, GitHub sırrından (RELEASE_KEYSTORE_BASE64) çözülerek verilir; depoda
        // durmaz. Tanımlı değilse (yerel derleme, sır eklenmeden önce) eski davranış sürer: sabit debug anahtarı.
        System.getenv("TP_RELEASE_STORE_FILE")?.takeIf { file(it).exists() }?.let { path ->
            create("release") {
                storeFile = file(path)
                storePassword = System.getenv("TP_RELEASE_STORE_PASSWORD")
                keyAlias = System.getenv("TP_RELEASE_KEY_ALIAS")
                keyPassword = System.getenv("TP_RELEASE_KEY_PASSWORD")
            }
        }
    }
    namespace = "com.techpulse.techpulse"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.techpulse.techpulse"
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
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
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

dependencies {
    // flutter_local_notifications için (Java 8+ zaman API'leri eski Android sürümlerinde)
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Masaüstü/katlanabilir cihazlarda desugaring ile görülen çökmeye karşı (eklentinin önerisi)
    implementation("androidx.window:window:1.0.0")
    implementation("androidx.window:window-java:1.0.0")
}
