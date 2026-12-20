package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.util.Locale

class EmojiSearchTest {
    private fun score(name: String, keywords: List<String>, query: String, localized: List<String> = emptyList()) =
        EmojiSearch.score(name, keywords, query) { localized }

    @Test
    fun normalizationIgnoresTheDefaultLocale() {
        val previous = Locale.getDefault()
        try {
            Locale.setDefault(Locale.forLanguageTag("tr-TR"))
            assertEquals("\u0131ce", "Ice".lowercase(Locale.getDefault()))
            assertEquals("ice", EmojiData.normalizeSearchText("Ice"))
            assertEquals("ice cream", EmojiData.normalizeSearchText("  ICE Cream "))
            assertEquals("istanbul", EmojiData.normalizeSearchText("\u0130stanbul"))
            assertEquals("cafe", EmojiData.normalizeSearchText("Café"))
            assertEquals(90, score(EmojiData.normalizeSearchText("ice cream"), emptyList(), EmojiData.normalizeSearchText("Ice")))
        } finally {
            Locale.setDefault(previous)
        }
    }

    @Test
    fun nonLatinQueriesMatchOnlyLocalizedKeywords() {
        val query = EmojiData.normalizeSearchText("кит")
        assertEquals("кит", query)
        assertEquals(0, score("kite", listOf("kite", "fly", "soar"), query, listOf("воздушный змей")))
        assertEquals(0, score("kitchen knife", listOf("kitchen", "knife"), query, listOf("нож")))
        assertEquals(80, score("spouting whale", listOf("whale", "spouting"), query, listOf("кит", "фонтан")))
    }

    @Test
    fun scoreLevelsKeepTheirPriority() {
        assertEquals(100, score("cat", listOf("pet"), "cat"))
        assertEquals(90, score("cat face", listOf("pet"), "cat"))
        assertEquals(80, score("grinning face", listOf("happy", "smile"), "smile"))
        assertEquals(80, score("grinning face", listOf("smiley", "smile"), "smile"))
        assertEquals(70, score("grinning face", listOf("smiling"), "smi"))
        assertEquals(70, score("grinning face", listOf("unsmiling", "smiling"), "smi"))
        assertEquals(70, score("grinning face", listOf("smiling", "unsmiling"), "smi"))
        assertEquals(50, score("grinning face", listOf("joy"), "face"))
        assertEquals(30, score("grinning face", listOf("joyful"), "oyf"))
        assertEquals(70, score("grinning face", listOf("joy"), "sonr", listOf("sonrisa")))
        assertEquals(80, score("grinning face", listOf("joy"), "sonrisa", listOf("sonrisa")))
        assertEquals(70, score("grinning face", listOf("joy"), "sonr", listOf("gran sonrisa")))
        assertEquals(30, score("grinning face", listOf("joy"), "risa", listOf("sonrisa")))
        assertEquals(80, score("grinning face", listOf("joy"), "risa", listOf("sonrisa", "risa")))
        assertEquals(70, score("grinning face", listOf("big-smile"), "smi"))
        assertTrue(score("grinning face", listOf("joy"), "herz", listOf("herzchen")) > score("flag: bosnia & herzegovina", listOf("flag"), "herz"))
        assertTrue(
            score("grinning face", listOf("joy"), "herz", listOf("herz")) >
                score("flag: bosnia & herzegovina", listOf("flag"), "herz", listOf("flagge: bosnien und herzegowina"))
        )
        assertEquals(0, score("grinning face", listOf("joy"), "xyz", listOf("sonrisa")))
        assertEquals(0, score("grinning face", listOf("joy"), "", listOf("sonrisa")))
    }

    @Test
    fun localizedKeywordsAreLookedUpOnlyWhenNeeded() {
        var lookups = 0
        assertEquals(100, EmojiSearch.score("cat", emptyList(), "cat") { lookups += 1; emptyList() })
        assertEquals(0, lookups)
        assertEquals(80, EmojiSearch.score("cat", emptyList(), "gato") { lookups += 1; listOf("gato") })
        assertEquals(1, lookups)
    }

    @Test
    fun localizedKeywordLookupIgnoresVariationSelectors() {
        val keywords = mapOf("\u2764" to listOf("corazon"), "\uD83D\uDE00" to listOf("sonrisa"))
        assertEquals(listOf("corazon"), EmojiSearch.localizedKeywords("\u2764\uFE0F", keywords))
        assertEquals(listOf("sonrisa"), EmojiSearch.localizedKeywords("\uD83D\uDE00", keywords))
        assertEquals(emptyList<String>(), EmojiSearch.localizedKeywords("\uD83D\uDE01", keywords))
    }

    private class Ranked(val emoji: String, val score: Int)

    private fun emoji(vararg codePoints: Int) = codePoints.joinToString("") { String(Character.toChars(it)) }

    private fun repoFile(path: String): File =
        generateSequence(File("").absoluteFile) { it.parentFile }.map { File(it, path) }.first { it.exists() }

    private fun translations(locale: String): Map<String, List<String>> {
        @Suppress("UNCHECKED_CAST")
        val raw = Json(repoFile("translations/$locale.json").readText()).parse() as Map<String, List<String>>
        return raw.mapValues { EmojiData.normalizedSearchKeywords(it.value) }
    }

    private val catalog: List<Triple<String, String, List<String>>> by lazy {
        @Suppress("UNCHECKED_CAST")
        val sections = Json(repoFile("android/src/main/assets/emojis.json").readText()).parse() as List<Map<String, Any?>>
        sections.flatMap { section ->
            @Suppress("UNCHECKED_CAST")
            (section["data"] as List<Map<String, Any?>>).map { item ->
                @Suppress("UNCHECKED_CAST")
                Triple(
                    item["emoji"] as String,
                    EmojiData.normalizeSearchText(item["name"] as String),
                    EmojiData.normalizedSearchKeywords(item["keywords"] as List<String>)
                )
            }
        }
    }

    private fun results(text: String, localized: Map<String, List<String>>): List<Ranked> {
        val query = EmojiData.normalizeSearchText(text)
        return catalog
            .map { (emoji, name, keywords) ->
                Ranked(emoji, EmojiSearch.score(name, keywords, query) { EmojiSearch.localizedKeywords(emoji, localized) })
            }
            .filter { it.score > 0 }
            .sortedByDescending { it.score }
    }

    private fun List<Ranked>.scoreOf(emoji: String) = firstOrNull { it.emoji == emoji }?.score

    private fun List<Ranked>.rankOf(emoji: String) = indexOfFirst { it.emoji == emoji }.also { assertTrue(it >= 0) }

    @Test
    fun exactLocalizedKeywordsOutrankPartialMatchesInTheCatalog() {
        val whale = results("кит", translations("ru"))
        assertEquals(80, whale.scoreOf(emoji(0x1F433)))
        assertEquals(80, whale.scoreOf(emoji(0x1F40B)))
        assertEquals(setOf(emoji(0x1F433), emoji(0x1F40B)), whale.take(2).map { it.emoji }.toSet())
        assertEquals(30, whale.scoreOf(emoji(0x1F99F)))
        assertEquals(null, whale.scoreOf(emoji(0x1FA81)))
        assertEquals(null, whale.scoreOf(emoji(0x1F52A)))

        val greek = translations("el")
        val apple = results("μήλο", greek)
        assertEquals(80, apple.scoreOf(emoji(0x1F34E)))
        assertEquals(80, apple.scoreOf(emoji(0x1F34F)))
        assertEquals(70, apple.scoreOf(emoji(0x1F967)))
        assertEquals(30, apple.scoreOf(emoji(0x1F992)))
        assertTrue(apple.rankOf(emoji(0x1F34E)) < apple.rankOf(emoji(0x1F992)))
        assertTrue(apple.rankOf(emoji(0x1F34F)) < apple.rankOf(emoji(0x1F992)))
        assertEquals(80, apple.first().score)

        val drinks = results("ποτά", greek)
        val exactDrinks = listOf(0x1F377, 0x1F378, 0x1F379, 0x1F37A, 0x1F37B).map { emoji(it) }
        exactDrinks.forEach { assertEquals(80, drinks.scoreOf(it)) }
        assertEquals(30, drinks.scoreOf(emoji(0x1F612)))
        assertEquals(30, drinks.scoreOf(emoji(0x1F99B)))
        val lastDrink = exactDrinks.maxOf { drinks.rankOf(it) }
        assertTrue(lastDrink < drinks.rankOf(emoji(0x1F612)))
        assertTrue(lastDrink < drinks.rankOf(emoji(0x1F99B)))

        val hearts = results("Herz", translations("de"))
        val heart = emoji(0x2764, 0xFE0F)
        val bosnia = emoji(0x1F1E7, 0x1F1E6)
        assertEquals(80, hearts.scoreOf(heart))
        assertTrue(hearts.rankOf(heart) < hearts.rankOf(bosnia))
        assertTrue(hearts.scoreOf(bosnia)!! < 80)
    }

    private class Json(private val text: String) {
        private var index = 0

        fun parse(): Any? = value().also { skipWhitespace() }

        private fun value(): Any? {
            skipWhitespace()
            return when (text[index]) {
                '{' -> obj()
                '[' -> array()
                '"' -> string()
                't' -> literal("true", true)
                'f' -> literal("false", false)
                'n' -> literal("null", null)
                else -> number()
            }
        }

        private fun obj(): Map<String, Any?> {
            val result = LinkedHashMap<String, Any?>()
            index++
            skipWhitespace()
            if (text[index] == '}') return result.also { index++ }
            while (true) {
                skipWhitespace()
                val key = string()
                skipWhitespace()
                expect(':')
                result[key] = value()
                skipWhitespace()
                if (text[index++] == '}') return result
            }
        }

        private fun array(): List<Any?> {
            val result = ArrayList<Any?>()
            index++
            skipWhitespace()
            if (text[index] == ']') return result.also { index++ }
            while (true) {
                result.add(value())
                skipWhitespace()
                if (text[index++] == ']') return result
            }
        }

        private fun string(): String {
            expect('"')
            val builder = StringBuilder()
            while (true) {
                val char = text[index++]
                when (char) {
                    '"' -> return builder.toString()
                    '\\' -> {
                        when (val escaped = text[index++]) {
                            'n' -> builder.append('\n')
                            't' -> builder.append('\t')
                            'r' -> builder.append('\r')
                            'b' -> builder.append('\b')
                            'f' -> builder.append('\u000C')
                            'u' -> {
                                builder.append(text.substring(index, index + 4).toInt(16).toChar())
                                index += 4
                            }
                            else -> builder.append(escaped)
                        }
                    }
                    else -> builder.append(char)
                }
            }
        }

        private fun number(): Double {
            val start = index
            while (index < text.length && text[index] in "+-0123456789.eE") index++
            return text.substring(start, index).toDouble()
        }

        private fun literal(word: String, result: Any?): Any? {
            check(text.startsWith(word, index))
            index += word.length
            return result
        }

        private fun expect(char: Char) {
            check(text[index] == char)
            index++
        }

        private fun skipWhitespace() {
            while (index < text.length && text[index].isWhitespace()) index++
        }
    }
}
