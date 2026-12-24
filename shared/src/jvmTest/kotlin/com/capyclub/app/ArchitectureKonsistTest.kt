package com.capyclub.app

import com.lemonappdev.konsist.api.Konsist
import com.lemonappdev.konsist.api.ext.list.modifierprovider.withDataModifier
import com.lemonappdev.konsist.api.ext.list.modifierprovider.withPublicOrDefaultModifier
import com.lemonappdev.konsist.api.ext.list.properties
import com.lemonappdev.konsist.api.verify.assertFalse
import com.lemonappdev.konsist.api.verify.assertTrue
import kotlin.test.Test
import kotlin.test.assertTrue

class ArchitectureKonsistTest {
	private val commonMainScope = Konsist.scopeFromDirectory("shared/src/commonMain/kotlin")
	private val productionScope =
		Konsist.scopeFromDirectories(
			listOf(
				"shared/src/commonMain/kotlin",
				"shared/src/jvmMain/kotlin",
				"shared/src/iosMain/kotlin",
			),
		)

	@Test
	fun publicCommonMainFunctionsAreSynchronous() {
		val scope = commonMainScope

		val functions = scope.functions(includeNested = true).withPublicOrDefaultModifier()

		assertTrue(functions.isNotEmpty())
		functions.assertFalse { it.hasSuspendModifier }
	}

	@Test
	fun productionFilesContainNoTddOrPrdReferences() {
		val pattern = Regex("""(TDD|PRD)\s*§""")

		val files = productionScope.files

		assertTrue(files.isNotEmpty())
		files.assertFalse { pattern.containsMatchIn(it.text) }
	}

	@Test
	fun productionFilesContainNoBareTodoComments() {
		val pattern = Regex("""\bTODO\b(?!\s*\(#\d+\))""")

		val files = productionScope.files

		assertTrue(files.isNotEmpty())
		files.assertFalse { pattern.containsMatchIn(it.text) }
	}

	@Test
	fun productionFilesContainNoForbiddenCommentMarkers() {
		val pattern = Regex("""\b(FIXME|STOPSHIP)\b""")

		val files = productionScope.files

		assertTrue(files.isNotEmpty())
		files.assertFalse { pattern.containsMatchIn(it.text) }
	}

	@Test
	fun publicCommonMainDataClassesHaveKDoc() {
		val scope = commonMainScope

		val dataClasses = scope.classes(includeNested = true).withDataModifier().withPublicOrDefaultModifier()

		assertTrue(dataClasses.isNotEmpty())
		dataClasses.assertTrue { it.hasKDoc }
	}

	@Test
	fun publicCommonMainInterfacesHaveKDoc() {
		val scope = commonMainScope

		val interfaces = scope.interfaces(includeNested = true).withPublicOrDefaultModifier()

		assertTrue(interfaces.isNotEmpty())
		interfaces.assertTrue { it.hasKDoc }
	}

	@Test
	fun publicCommonMainDataClassesUseTypedSubscriptionTierInsteadOfIsProBoolean() {
		val scope = commonMainScope

		val properties =
			scope
				.classes(includeNested = true)
				.withDataModifier()
				.withPublicOrDefaultModifier()
				.properties()

		assertTrue(properties.isNotEmpty())
		properties.assertFalse { property ->
			property.name == "isPro" && property.hasType { it.name == "Boolean" }
		}
	}

	@Test
	fun commonMainClassesResideInCapyClubPackage() {
		val scope = commonMainScope

		val classes = scope.classes(includeNested = true)

		assertTrue(classes.isNotEmpty())
		classes.assertTrue { it.resideInPackage("com.capyclub.app..") }
	}
}
