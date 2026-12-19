package expo.community.modules.emojisheet

import android.content.res.Configuration
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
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
}
