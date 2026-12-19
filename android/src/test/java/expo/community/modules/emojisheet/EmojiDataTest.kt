package expo.community.modules.emojisheet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class EmojiDataTest {
    @Test
    fun systemEmojiVersionMatchesTheFontEachReleaseShipped() {
        val expected = mapOf(
            24 to 3.0,
            25 to 4.0,
            26 to 5.0,
            27 to 5.0,
            28 to 11.0,
            29 to 12.0,
            30 to 13.0,
            31 to 13.1,
            32 to 14.0,
            33 to 14.0,
            34 to 15.0,
            35 to 15.1,
            36 to 16.0,
            37 to 16.0
        )
        for ((sdk, version) in expected) {
            assertEquals("API $sdk", version, EmojiData.systemEmojiVersion(sdk), 0.0)
        }
    }

    @Test
    fun newerEmojiNeedARenderer() {
        var checks = 0
        assertTrue(EmojiData.isAvailable(14.0, 14.0) { checks++; false })
        assertEquals(0, checks)
        assertFalse(EmojiData.isAvailable(15.0, 14.0) { checks++; false })
        assertEquals(1, checks)
        assertTrue(EmojiData.isAvailable(16.0, 14.0) { checks++; true })
        assertEquals(2, checks)
    }

    @Test
    fun unknownCategoriesCapitalizeEveryWordLikeIos() {
        assertEquals("Custom Category", EmojiData.displayName("custom_category"))
        assertEquals("Smileys & Emotion", EmojiData.displayName("smileys_emotion"))
        assertEquals("Mine", EmojiData.displayName("custom_category", mapOf("custom_category" to "Mine")))
    }
}
