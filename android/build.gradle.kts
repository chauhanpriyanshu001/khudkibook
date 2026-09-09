fun namespaceFromManifest(project: Project): String? {
    val manifestFile = project.file("src/main/AndroidManifest.xml")
    if (!manifestFile.exists()) return null
    return Regex("""package\s*=\s*"([^"]+)"""")
        .find(manifestFile.readText())
        ?.groupValues
        ?.get(1)
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

subprojects {
    afterEvaluate {
        if (project.hasProperty("android")) {
            val androidExtension = project.extensions.findByName("android")
            if (androidExtension is com.android.build.gradle.BaseExtension) {
                androidExtension.compileSdkVersion(36)
                if (androidExtension.namespace.isNullOrBlank()) {
                    androidExtension.namespace = namespaceFromManifest(project) ?: project.group.toString()
                }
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
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
