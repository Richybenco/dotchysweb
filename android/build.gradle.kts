buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        // Plugin de servicios de Google para Firebase - Indispensable para notificaciones
        classpath("com.google.gms:google-services:4.4.1")
        
        // Plugin de Kotlin (opcional pero recomendado para evitar conflictos de Gradle)
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:1.9.22")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Configuración de los directorios de construcción para Flutter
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