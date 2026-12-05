allprojects {
    repositories {
        google()
        mavenCentral()
    }
    // CameraX 1.5.3 can crash when an active recording stops as the app
    // backgrounds and the camera is rebound (AndroidX bug 572632367).
    // Pick the stable release containing the upstream Recorder fix while
    // retaining the current Flutter camera plugin and Dart API.
    configurations.configureEach {
        resolutionStrategy.eachDependency {
            if (requested.group == "androidx.camera" && requested.name in setOf(
                    "camera-core", "camera-camera2", "camera-lifecycle", "camera-video"
                )) {
                useVersion("1.7.0")
                because("Fix CameraX Recorder STOPPING state crash during lifecycle transitions")
            }
        }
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
// file_picker 8.3.7 declares compileSdk 34, but its resolved Android
// lifecycle dependency requires 36. Keep its public Dart API unchanged.
subprojects {
    if (name == "file_picker") {
        plugins.withId("com.android.library") {
            extensions.configure<com.android.build.api.variant.LibraryAndroidComponentsExtension>("androidComponents") {
                finalizeDsl { it.compileSdk = 36 }
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
