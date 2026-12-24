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
	compilerOptions.freeCompilerArgs.add("-Xexpect-actual-classes")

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
