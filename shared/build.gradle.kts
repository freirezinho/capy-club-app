import io.gitlab.arturbosch.detekt.Detekt
import org.jetbrains.kotlin.gradle.plugin.mpp.apple.XCFramework

plugins {
	alias(libs.plugins.kotlin.multiplatform)
	alias(libs.plugins.sqldelight)
	alias(libs.plugins.skie)
	alias(libs.plugins.detekt)
}

kotlin {
	jvmToolchain(17)
	compilerOptions {
		freeCompilerArgs.add("-Xexpect-actual-classes")
		optIn.add("kotlin.experimental.ExperimentalObjCName")
	}

	jvm()

	val xcf = XCFramework("CapyClubShared")
	listOf(iosArm64(), iosSimulatorArm64(), iosX64()).forEach { target ->
		target.binaries.framework {
			baseName = "CapyClubShared"
			isStatic = true
			xcf.add(this)
		}
	}

	sourceSets {
		commonMain.dependencies {
			implementation(libs.sqldelight.runtime)
		}
		commonTest.dependencies {
			implementation(libs.kotlin.test)
		}
		iosMain.dependencies {
			implementation(libs.sqldelight.native.driver)
		}
		jvmMain.dependencies {
			implementation(libs.sqldelight.sqlite.driver)
		}
		jvmTest.dependencies {
			implementation(libs.kotlin.test)
			implementation(libs.konsist)
		}
	}
}

detekt {
	buildUponDefaultConfig = true
	config.setFrom(rootProject.file("config/detekt/detekt.yml"))
	source.setFrom(
		"src/commonMain/kotlin",
		"src/jvmMain/kotlin",
		"src/iosMain/kotlin",
	)
}

tasks.withType<Detekt>().configureEach {
	exclude("**/build/**")
}

sqldelight {
	databases {
		create("CapyClubDatabase") {
			packageName.set("com.capyclub.app.db")
			// Synchronous API only: the KMP core never exports suspend/Flow to Swift.
			generateAsync.set(false)
			dialect(libs.sqldelight.sqlite.dialect)
		}
	}
}

val iosXCFrameworkOutputDir = rootProject.layout.projectDirectory.dir(
	"ios/CapyClubKit/Frameworks/CapyClubShared.xcframework",
)

val syncIosSimulatorXCFramework by tasks.registering(Exec::class) {
	group = "build"
	description = "Builds the iosSimulatorArm64 debug framework and packages it as an XCFramework inside CapyClubKit."
	dependsOn("linkDebugFrameworkIosSimulatorArm64")
	val simulatorFrameworkDir = layout.buildDirectory.dir("bin/iosSimulatorArm64/debugFramework/CapyClubShared.framework")
	doFirst {
		iosXCFrameworkOutputDir.asFile.deleteRecursively()
		iosXCFrameworkOutputDir.asFile.parentFile.mkdirs()
	}
	commandLine(
		"xcodebuild",
		"-create-xcframework",
		"-framework",
		simulatorFrameworkDir.get().asFile.absolutePath,
		"-output",
		iosXCFrameworkOutputDir.asFile.absolutePath,
	)
}

val syncIosDebugXCFramework by tasks.registering(Sync::class) {
	group = "build"
	description = "Assembles the multi-arch debug XCFramework and syncs it into CapyClubKit."
	dependsOn("assembleCapyClubSharedDebugXCFramework")
	from(layout.buildDirectory.dir("XCFrameworks/debug/CapyClubShared.xcframework"))
	into(iosXCFrameworkOutputDir)
}

val syncIosReleaseXCFramework by tasks.registering(Sync::class) {
	group = "build"
	description = "Assembles the multi-arch release XCFramework and syncs it into CapyClubKit."
	dependsOn("assembleCapyClubSharedReleaseXCFramework")
	from(layout.buildDirectory.dir("XCFrameworks/release/CapyClubShared.xcframework"))
	into(iosXCFrameworkOutputDir)
}
