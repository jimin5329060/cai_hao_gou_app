import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 读取正式发布签名配置：密码存放在 android/key.properties（已被 .gitignore 忽略，不会提交）
// 备案登记的公钥/MD5 必须来自这枚正式证书，且正式包必须用同一证书签名，两者才能对得上
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
keystoreProperties.load(FileInputStream(keystorePropertiesFile))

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
            applicationId = "com.xkhycaihaogou.app.dev"
            resValue("string", "app_name", "菜好记 Dev")
        }
        create("uat") {
            dimension = "env"
            // 预发包：包名加 .uat 后缀
            applicationId = "com.xkhycaihaogou.app.uat"
            resValue("string", "app_name", "菜好记 UAT")
        }
        create("pro") {
            dimension = "env"
            // 正式包：沿用主包名
            applicationId = "com.xkhycaihaogou.app"
            resValue("string", "app_name", "菜好记")
        }
    }

    // 正式发布签名：使用 key.properties 中配置的正式 keystore
    // dev/uat/pro 三个 flavor 的 release 包都会用这枚证书签名，与备案登记的证书保持一致
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
        }
    }

    buildTypes {
        release {
            // 正式包用正式证书；debug 包仍沿用默认的 debug 签名，不影响日常调试
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}
