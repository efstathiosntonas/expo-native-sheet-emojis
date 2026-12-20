package expo.community.modules.emojisheet

import android.content.res.Configuration
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Test

class EmojiSheetThemeTest {
    @Test
    fun namedAndSystemPalettesUseTheSameInactiveIconColors() {
        val day = Configuration.UI_MODE_NIGHT_NO
        val night = Configuration.UI_MODE_NIGHT_YES
        val light = EmojiSheetTheme.fromName("light", night)
        val dark = EmojiSheetTheme.fromName("dark", day)

        assertEquals(0x80000000.toInt(), light.categoryIconColor)
        assertEquals(0x80FFFFFF.toInt(), dark.categoryIconColor)
        assertEquals(light, EmojiSheetTheme.fromName("system", day))
        assertEquals(light, EmojiSheetTheme.fromName("system"))
        assertEquals(dark, EmojiSheetTheme.fromName("system", night))
        assertEquals(dark, EmojiSheetTheme.fromName("system", night or Configuration.UI_MODE_TYPE_CAR))
        assertNotEquals(light.searchBarBackgroundColor, dark.searchBarBackgroundColor)
    }

    @Test
    fun explicitInactiveIconColorIsIndependentOfSecondaryText() {
        val icon = 0x40123456
        val custom = EmojiSheetTheme.light.copy(categoryIconColor = icon)
        assertEquals(icon, custom.categoryIconColor)
        assertEquals(EmojiSheetTheme.light.textSecondaryColor, custom.textSecondaryColor)
        assertNotEquals(EmojiSheetTheme.light, custom)
    }

    @Test
    fun parsesOnlyTrimmedRrggbbAndRrggbbaaHex() {
        assertEquals(0xFFEA4578.toInt(), EmojiSheetTheme.parseColor("#EA4578"))
        assertEquals(0x80EA4578.toInt(), EmojiSheetTheme.parseColor("#ea457880"))
        assertEquals(0x26FFFFFF, EmojiSheetTheme.parseColor(" #FFFFFF26\n"))
        listOf(null, "", "#", "#FFF", "#1234567", "#123456789", "#GGGGGG", "#+12345", "#-1234567", "red", "FFFFFF", "#１２３４５６")
            .forEach { assertNull(it, EmojiSheetTheme.parseColor(it)) }
    }

    @Test
    fun exportedPresetsMatchTheNamedPalettes() {
        val light = mapOf(
            "backgroundColor" to "#FFFFFFFF",
            "searchBarBackgroundColor" to "#F0F0F0FF",
            "textColor" to "#000000FF",
            "textSecondaryColor" to "#00000080",
            "accentColor" to "#EA4578FF",
            "dividerColor" to "#E0E0E0FF",
            "categoryIconColor" to "#00000080",
            "categoryActiveIconColor" to "#EA4578FF",
            "categoryActiveBackgroundColor" to "#E0E0E0FF",
            "handleColor" to "#B8B8B8FF",
            "categoryBarBackgroundColor" to "#FFFFFFFF",
            "backdropOpacity" to 0.22
        )
        val dark = mapOf(
            "backgroundColor" to "#1A1A2EFF",
            "searchBarBackgroundColor" to "#2A2F39FF",
            "textColor" to "#FFFFFFFF",
            "textSecondaryColor" to "#FFFFFF99",
            "accentColor" to "#EA4578FF",
            "dividerColor" to "#FFFFFF26",
            "categoryIconColor" to "#FFFFFF80",
            "categoryActiveIconColor" to "#EA4578FF",
            "categoryActiveBackgroundColor" to "#FFFFFF26",
            "handleColor" to "#808080FF",
            "categoryBarBackgroundColor" to "#1A1A2EFF",
            "backdropOpacity" to 0.4
        )
        assertEquals(EmojiSheetTheme.light, EmojiSheetTheme.custom(light))
        assertEquals(EmojiSheetTheme.dark, EmojiSheetTheme.custom(dark))
        assertEquals(0.22f, EmojiSheetTheme.light.defaultBackdropOpacity)
        assertEquals(0.4f, EmojiSheetTheme.dark.defaultBackdropOpacity)
    }

    @Test
    fun customThemeFallbacksComeFromTheConstructor() {
        assertEquals(EmojiSheetTheme.light, EmojiSheetTheme.custom(emptyMap()))
        val partial = EmojiSheetTheme.custom(
            mapOf(
                "backgroundColor" to "#102030FF",
                "textSecondaryColor" to "#40506070",
                "accentColor" to "#708090FF",
                "dividerColor" to "#A0B0C0FF",
                "searchTextColor" to "#01020304",
                "handleColor" to "red"
            )
        )
        assertEquals(0xFF102030.toInt(), partial.categoryBarBackgroundColor)
        assertEquals(0x70405060, partial.categoryIconColor)
        assertEquals(0xFF708090.toInt(), partial.categoryActiveIconColor)
        assertEquals(0xFFA0B0C0.toInt(), partial.categoryActiveBackgroundColor)
        assertEquals(EmojiSheetTheme.LIGHT_HANDLE_COLOR, partial.handleColor)
        assertEquals(0x04010203, partial.searchTextColor)
        assertNull(partial.placeholderTextColor)
        assertEquals(0.22f, partial.defaultBackdropOpacity)
        assertEquals(0f, EmojiSheetTheme.custom(mapOf("backdropOpacity" to 0.0)).defaultBackdropOpacity)
    }

    @Test
    fun backdropOpacityIsAFiniteClampedNumber() {
        assertEquals(0f, EmojiSheetTheme.backdropOpacity(0))
        assertEquals(1f, EmojiSheetTheme.backdropOpacity(1.5))
        assertEquals(0f, EmojiSheetTheme.backdropOpacity(-1.0))
        assertEquals(0.4f, EmojiSheetTheme.backdropOpacity(0.4))
        assertNull(EmojiSheetTheme.backdropOpacity(Double.NaN))
        assertNull(EmojiSheetTheme.backdropOpacity("0.5"))
        assertNull(EmojiSheetTheme.backdropOpacity(null))
    }
}
