package expo.community.modules.emojisheet

import expo.community.modules.emojisheet.EmojiSheetPresentationGate.Decision
import org.junit.Assert.assertEquals
import org.junit.Test

class EmojiSheetPresentationGateTest {
    @Test
    fun noCurrentSheetAlwaysPresents() {
        for (closing in listOf(false, true)) {
            for (attached in listOf(false, true)) {
                assertEquals(Decision.PRESENT, EmojiSheetPresentationGate.decide(false, closing, attached))
            }
        }
    }

    @Test
    fun openSheetRejectsButClosingOrDetachedSheetIsReplaced() {
        assertEquals(Decision.REJECT, EmojiSheetPresentationGate.decide(true, isClosing = false, isAttached = true))
        assertEquals(Decision.REPLACE, EmojiSheetPresentationGate.decide(true, isClosing = true, isAttached = true))
        assertEquals(Decision.REPLACE, EmojiSheetPresentationGate.decide(true, isClosing = false, isAttached = false))
        assertEquals(Decision.REPLACE, EmojiSheetPresentationGate.decide(true, isClosing = true, isAttached = false))
    }
}
