allprojects {
    repositories {
        maven { url = uri("https://maven.aliyun.com/repository/google") }
        maven { url = uri("https://maven.aliyun.com/repository/public") }
        maven { url = uri("https://storage.googleapis.com/download.flutter.io") }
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
// 统一把所有 Flutter 插件的 compileSdk 提升到 36（部分旧插件写死 34，
// 与 flutter_plugin_android_lifecycle 要求的 36 冲突）。
// afterEvaluate 必须在子项目评估前注册，才能早于 AGP 读取 compileSdk。
// AGP 9 下部分插件（如 screen_protector）以为有内置 Kotlin 支持就不 apply kotlin-android，
// 结果 src/main/kotlin 里的 .kt 根本不编译（只剩 R.class）。这里统一补上。
subprojects {
    val needsKotlin = project.name != "app" &&
        File(project.projectDir, "src/main/kotlin").isDirectory &&
        !project.plugins.hasPlugin("org.jetbrains.kotlin.android")
    if (needsKotlin) {
        project.pluginManager.apply("org.jetbrains.kotlin.android")
        // 统一到 Java 17 / Kotlin 17：Flutter 3.50 给插件模块设的也是 17，
        // 这样既不会出现 Java/Kotlin target 不一致，也不会引入需要 API 36 的符号。
        project.afterEvaluate {
            project.extensions
                .findByType(com.android.build.gradle.LibraryExtension::class.java)
                ?.compileOptions?.apply {
                    sourceCompatibility = JavaVersion.VERSION_17
                    targetCompatibility = JavaVersion.VERSION_17
                }
            project.tasks
                .withType(org.jetbrains.kotlin.gradle.tasks.KotlinJvmCompile::class.java)
                .configureEach {
                    compilerOptions.jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
                }
        }
    }
}

subprojects {
    afterEvaluate {
        if (project.plugins.hasPlugin("com.android.library")) {
            val android = project.extensions
                .findByType(com.android.build.gradle.LibraryExtension::class.java)
            android?.compileSdk = 36
            // 注意：不要给插件抬 Java 21，本机 android-36 platform 是从 34 复制的，
            // 缺少 BAKLAVA / Locale.of 等新符号，反而会编译失败。
        }
    }
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
