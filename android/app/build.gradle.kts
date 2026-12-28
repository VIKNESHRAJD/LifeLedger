import java.io.File

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

// Direct distribution uses an explicit opt-in; ordinary development remains debug-signed.
val productionSigning = when (providers.environmentVariable("LIFELEDGER_PRODUCTION_SIGNING").orNull) {
    null, "", "0" -> false
    "1" -> true
    else -> error("LIFELEDGER_PRODUCTION_SIGNING must be 0 or 1")
}

fun signingEnv(name: String): String =
    providers.environmentVariable(name).orNull?.takeIf { it.isNotBlank() }
        ?: error("Production signing requires " + name)

android {
    if (productionSigning) {
        signingConfigs {
            create("lifeledgerProduction") {
                val supplied = File(signingEnv("LIFELEDGER_KEYSTORE"))
                val key = supplied.canonicalFile
                require(supplied.isAbsolute && key.isFile &&
                    !key.toPath().startsWith(rootProject.projectDir.parentFile.canonicalFile.toPath())) {
                    "Approved keystore must exist outside the LifeLedger repository"
                }
                storeFile = key
                storePassword = signingEnv("LIFELEDGER_STORE_PASSWORD")
                keyAlias = signingEnv("LIFELEDGER_KEY_ALIAS")
                keyPassword = signingEnv("LIFELEDGER_KEY_PASSWORD")
            }
        }
    }
    namespace = "com.vikneshraj.vikneshrajd"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.vikneshraj.vikneshrajd"

        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion

        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (productionSigning) "lifeledgerProduction" else "debug")

            // LifeLedger release optimisation
            isMinifyEnabled = true
            isShrinkResources = true

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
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

// LifeLedger bilingual receipt OCR
dependencies {
    implementation("cz.adaptech.tesseract4android:tesseract4android:4.9.0")
}
