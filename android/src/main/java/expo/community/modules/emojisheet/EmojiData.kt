package expo.community.modules.emojisheet

import android.content.Context
import android.os.Build
import org.json.JSONArray
import java.text.Normalizer
import java.util.Locale

data class EmojiItem(
    val emoji: String,
    val name: String,
    val toneTemplate: String?,
    val id: String,
    val normalizedName: String,
    val normalizedKeywords: List<String>
) {
    val toneEnabled: Boolean get() = toneTemplate != null

    fun applyingSkinTone(modifier: Int): String {
        if (toneTemplate == null || modifier !in EmojiData.skinToneModifiers) return emoji
        // The light variant may have two modifiers, one for each person.
        return toneTemplate.replace("🏻", String(Character.toChars(modifier)))
    }
}

data class EmojiCategory(
    val title: String,
    val data: List<EmojiItem>
)

object EmojiData {

    private val COMBINING_MARKS_REGEX = "\\p{Mn}+".toRegex()

    val categoryDisplayNames = mapOf(
        "frequently_used" to "Frequently Used",
        "smileys_emotion" to "Smileys & Emotion",
        "people_body" to "People & Body",
        "animals_nature" to "Animals & Nature",
        "food_drink" to "Food & Drink",
        "travel_places" to "Travel & Places",
        "activities" to "Activities",
        "objects" to "Objects",
        "symbols" to "Symbols",
        "flags" to "Flags",
        "search_results" to "Search Results"
    )


    fun loadCategories(context: Context): List<EmojiCategory> {
        val json = context.assets.open("emojis.json").bufferedReader().use { it.readText() }
        val array = JSONArray(json)
        val categories = mutableListOf<EmojiCategory>()
        val maxVersion = maxSupportedEmojiVersion()
        for (i in 0 until array.length()) {
            val obj = array.getJSONObject(i)
            val title = obj.getString("title")
            val dataArray = obj.getJSONArray("data")
            val items = mutableListOf<EmojiItem>()
            for (j in 0 until dataArray.length()) {
                val item = dataArray.getJSONObject(j)
                val emojiVersion = item.getString("v").toDoubleOrNull() ?: 0.0
                if (emojiVersion > maxVersion) continue
                val keywordsArray = item.getJSONArray("keywords")
                val keywords = mutableListOf<String>()
                for (k in 0 until keywordsArray.length()) {
                    keywords.add(keywordsArray.getString(k))
                }
                val name = item.getString("name")
                val toneVersion = item.optDouble("toneVersion", emojiVersion)
                val toneTemplate = if (toneVersion <= maxVersion) item.opt("toneTemplate") as? String else null
                items.add(
                    EmojiItem(
                        emoji = item.getString("emoji"),
                        name = name,
                        toneTemplate = toneTemplate,
                        id = item.getString("id"),
                        normalizedName = normalizeSearchText(name),
                        normalizedKeywords = normalizedSearchKeywords(keywords)
                    )
                )
            }
            categories.add(EmojiCategory(title = title, data = items))
        }
        return categories
    }

    // API level → max Unicode emoji version (conservative estimates)
    private fun maxSupportedEmojiVersion(): Double {
        return when {
            Build.VERSION.SDK_INT >= 35 -> 16.0
            Build.VERSION.SDK_INT >= 34 -> 15.0
            Build.VERSION.SDK_INT >= 33 -> 15.0
            Build.VERSION.SDK_INT >= 32 -> 14.0
            Build.VERSION.SDK_INT >= 31 -> 14.0
            Build.VERSION.SDK_INT >= 30 -> 13.1
            Build.VERSION.SDK_INT >= 29 -> 12.1
            Build.VERSION.SDK_INT >= 28 -> 11.0
            else -> 11.0
        }
    }

    fun normalizeSearchText(text: String): String {
        val normalized = Normalizer.normalize(text, Normalizer.Form.NFD)
            .replace(COMBINING_MARKS_REGEX, "")
        return normalized
            .trim()
            .lowercase(Locale.ROOT)
    }

    fun normalizedSearchVariants(text: String): Set<String> {
        return setOf(normalizeSearchText(text)).filter { it.isNotBlank() }.toSet()
    }

    fun normalizedSearchKeywords(keywords: List<String>): List<String> {
        return keywords
            .asSequence()
            .map(::normalizeSearchText)
            .filter { it.isNotBlank() }
            .distinct()
            .toList()
    }

    // The legacy keycap ID excluded both # and *.
    internal fun effectiveExclusions(ids: Set<String>): Set<String> =
        if ("keycap" in ids && "keycap_asterisk" !in ids) ids + "keycap_asterisk" else ids

    fun displayName(categoryTitle: String, customNames: Map<String, String>? = null): String {
        customNames?.get(categoryTitle)?.let { return it }
        return categoryDisplayNames[categoryTitle] ?: categoryTitle.replace("_", " ")
            .replaceFirstChar { it.uppercase() }
    }

    val skinToneModifiers = listOf(
        0x1F3FB, // Light
        0x1F3FC, // Medium-light
        0x1F3FD, // Medium
        0x1F3FE, // Medium-dark
        0x1F3FF  // Dark
    )
}
