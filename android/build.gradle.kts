import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile

buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        classpath("com.google.gms:google-services:4.4.0")
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}
// receive_sharing_intent 1.8.0: Java tarafı JVM 11 derleniyor; Kotlin
// hedefini aynı seviyeye sabitle (yoksa 1.8 kalıp "inconsistent JVM target"
// hatası veriyor).
subprojects {
    if (name == "receive_sharing_intent") {
        tasks.withType<KotlinCompile>().configureEach {
            compilerOptions {
                jvmTarget.set(JvmTarget.JVM_11)
            }
        }
    }
}

// Bazı eski plugin'ler (flutter_webrtc vb.) compileSdk'yı 31'de sabitliyor;
// androidx bağımlılıkları 34+ istediği için hepsini 36'ya çek.
subprojects {
    fun bumpCompileSdk() {
        if (pluginManager.hasPlugin("com.android.library")) {
            the<com.android.build.gradle.LibraryExtension>().compileSdk = 36
        }
    }
    if (state.executed) bumpCompileSdk() else afterEvaluate { bumpCompileSdk() }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
