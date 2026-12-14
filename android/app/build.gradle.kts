plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.caihaogou.changhaogou"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // 包名按渠道分别在 productFlavors 中定义（dev / uat / pro 各自独立）
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // 环境维度：dev / uat / pro 三个独立 App，包名不同可同时安装在一台手机上
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            // 开发包：包名加 .dev 后缀，与 uat / 正式包区分
            applicationId = "com.caihaogou.app.dev"
            resValue("string", "app_name", "菜好购 Dev")
        }
        create("uat") {
            dimension = "env"
            // 预发包：包名加 .uat 后缀
            applicationId = "com.caihaogou.app.uat"
            resValue("string", "app_name", "菜好购 UAT")
        }
        create("pro") {
            dimension = "env"
            // 正式包：沿用主包名
            applicationId = "com.caihaogou.app"
            resValue("string", "app_name", "菜好购")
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

flutter {
    source = "../.."
}
