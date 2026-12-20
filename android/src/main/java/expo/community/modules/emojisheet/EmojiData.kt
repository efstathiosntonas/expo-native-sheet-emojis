package expo.community.modules.emojisheet

import android.content.Context
import android.graphics.Paint
import android.os.Build
import androidx.core.graphics.PaintCompat
import androidx.emoji2.text.EmojiCompat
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
        val maxVersion = systemEmojiVersion(Build.VERSION.SDK_INT)
        val paint = Paint()
        val renders = { text: String -> canRender(text, paint) }
        for (i in 0 until array.length()) {
            val obj = array.getJSONObject(i)
            val title = obj.getString("title")
            val dataArray = obj.getJSONArray("data")
            val items = mutableListOf<EmojiItem>()
            for (j in 0 until dataArray.length()) {
                val item = dataArray.getJSONObject(j)
                val emojiVersion = item.getString("v").toDoubleOrNull() ?: 0.0
                val emoji = item.getString("emoji")
                if (!isAvailable(emojiVersion, maxVersion) { renders(emoji) }) continue
                val keywordsArray = item.getJSONArray("keywords")
                val keywords = mutableListOf<String>()
                for (k in 0 until keywordsArray.length()) {
                    keywords.add(keywordsArray.getString(k))
                }
                val name = item.getString("name")
                val toneVersion = item.optDouble("toneVersion", emojiVersion)
                val toneTemplate = (item.opt("toneTemplate") as? String)
                    ?.takeIf { template -> isAvailable(toneVersion, maxVersion) { renders(template) } }
                items.add(
                    EmojiItem(
                        emoji = emoji,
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

    internal fun systemEmojiVersion(sdkInt: Int): Double = when {
        sdkInt >= 36 -> 16.0
        sdkInt >= 35 -> 15.1
        sdkInt >= 34 -> 15.0
        sdkInt >= 32 -> 14.0
        sdkInt >= 31 -> 13.1
        sdkInt >= 30 -> 13.0
        sdkInt >= 29 -> 12.0
        sdkInt >= 28 -> 11.0
        sdkInt >= 26 -> 5.0
        sdkInt >= 25 -> 4.0
        else -> 3.0
    }

    internal inline fun isAvailable(version: Double, systemVersion: Double, canRender: () -> Boolean): Boolean =
        version <= systemVersion || canRender()

    private fun canRender(text: String, paint: Paint): Boolean {
        if (EmojiCompat.isConfigured()) {
            val compat = EmojiCompat.get()
            when (compat.loadState) {
                EmojiCompat.LOAD_STATE_SUCCEEDED ->
                    if (compat.getEmojiMatch(text, Int.MAX_VALUE) == EmojiCompat.EMOJI_SUPPORTED) return true
                EmojiCompat.LOAD_STATE_FAILED -> Unit
                else -> return true
            }
        }
        return PaintCompat.hasGlyph(paint, text)
    }

    fun normalizeSearchText(text: String): String {
        val normalized = Normalizer.normalize(text, Normalizer.Form.NFD)
            .replace(COMBINING_MARKS_REGEX, "")
        return normalized
            .trim()
            .lowercase(Locale.ROOT)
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
        return categoryDisplayNames[categoryTitle] ?: categoryTitle.split('_')
            .filter { it.isNotEmpty() }
            .joinToString(" ") { word -> word.lowercase(Locale.ROOT).replaceFirstChar { it.titlecase(Locale.ROOT) } }
    }

    val skinToneModifiers = listOf(
        0x1F3FB, // Light
        0x1F3FC, // Medium-light
        0x1F3FD, // Medium
        0x1F3FE, // Medium-dark
        0x1F3FF  // Dark
    )
}
