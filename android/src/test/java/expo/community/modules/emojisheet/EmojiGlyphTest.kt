package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Test

class EmojiGlyphTest {
    @Test
    fun glyphTextColorIsFullyOpaqueSoColorEmojiAreNotWashedOut() {
        assertEquals(0xFF, EmojiGlyph.TEXT_COLOR ushr 24)
    }
}
