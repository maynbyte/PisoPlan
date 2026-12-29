plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}
val signed = System.getenv("PISOPLAN_KEYSTORE") != null
android {
    namespace = "ph.pisoplan.app"
    compileSdk = 35
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    defaultConfig {
        applicationId = "ph.pisoplan.app"
        minSdk = 26
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    signingConfigs {
        if (signed) create("production") {
            storeFile = file(System.getenv("PISOPLAN_KEYSTORE"))
            storePassword = System.getenv("PISOPLAN_STORE_PASSWORD")
            keyAlias = System.getenv("PISOPLAN_ALIAS")
            keyPassword = System.getenv("PISOPLAN_KEY_PASSWORD")
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (signed) "production" else "debug")
        }
    }
}
flutter { source = "../.." }
