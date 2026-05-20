// 1. Tambahkan blok plugins ini di PALING ATAS
plugins {
    // Tambahkan plugin Google Services di sini
    id("com.google.gms.google-services") version "4.4.4" apply false
}

// 2. Kode bawaan yang Anda tanyakan ditaruh tepat di bawahnya
allprojects {
    repositories {
        google()
        mavenCentral()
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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}