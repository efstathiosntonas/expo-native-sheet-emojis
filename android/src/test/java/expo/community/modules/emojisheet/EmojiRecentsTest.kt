package expo.community.modules.emojisheet

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotSame
import org.junit.Test

class EmojiRecentsTest {
    private val catalog = mapOf("a" to "A", "b" to "B", "c" to "C")

    @Test
    fun limitAppliesAfterMissingAndExcludedEntriesAreSkipped() {
        val history = mapOf("missing_time" to 40L, "a_time" to 30L, "b_time" to 20L, "c_time" to 10L)
        val ids = EmojiRecents.orderedIds(history)
        assertEquals(listOf("B"), EmojiRecents.items(ids, catalog, setOf("a"), 1))
        assertEquals(listOf(1, 3), EmojiRecents.items(ids, mapOf("a" to 1, "c" to 3), emptySet(), 3))
        assertEquals(emptyList<String>(), EmojiRecents.items(ids, catalog, emptySet(), 0))
        val cleared = EmojiRecents.orderedIds(emptyMap<String, Long>())
        assertEquals(emptyList<String>(), EmojiRecents.items(cleared, catalog, emptySet(), 1))
    }

    @Test
    fun actualSelectionTimeBeatsLocalMidnightAndUsageCount() {
        val history = mapOf(
            "a_count" to 20, "a_day" to 100L, "a_time" to 200L,
            "b_count" to 1, "b_day" to 90L, "b_time" to 300L,
            EmojiRecents.timeKey("c") to 300L
        )
        assertEquals(listOf("B", "C", "A"), EmojiRecents.items(EmojiRecents.orderedIds(history), catalog, emptySet(), 10))
    }

    @Test
    fun legacyRecordsSurviveAndReselectionDoesNotDuplicateThem() {
        val history = mutableMapOf<String, Any>("a_count" to 7, "b_count" to 1, "b_day" to 5L)
        val initial = EmojiRecents.orderedIds(history)
        assertEquals(listOf("B", "A"), EmojiRecents.items(initial, catalog, emptySet(), 10))
        history[EmojiRecents.timeKey("a")] = 10L
        assertEquals(listOf("A", "B"), EmojiRecents.items(EmojiRecents.orderedIds(history), catalog, emptySet(), 10))
        assertEquals(listOf("b", "a"), initial)
    }

    @Test
    fun coldAttachAndClearWaitForOneOffThreadLoad() = runBlocking {
        val loader = EmojiPreferenceLoader()
        val caller = Thread.currentThread()
        val started = CompletableDeferred<Thread>()
        val release = CompletableDeferred<Unit>()
        val order = mutableListOf<String>()
        val attach = launch {
            loader.ensureLoaded {
                started.complete(Thread.currentThread())
                release.await()
            }
            order.add("attached")
        }
        assertNotSame(caller, started.await())
        val clear = launch(start = CoroutineStart.UNDISPATCHED) {
            loader.ensureLoaded { error("Repeated cold read") }
            order.add("cleared")
        }
        assertFalse(clear.isCompleted)
        release.complete(Unit)
        attach.join()
        clear.join()
        loader.ensureLoaded { error("Warm access started another read") }
        assertEquals(listOf("attached", "cleared"), order)
    }

    @Test
    fun detachDuringColdLoadDoesNotPublishReadiness() = runBlocking {
        val loader = EmojiPreferenceLoader()
        val started = CompletableDeferred<Unit>()
        val attach = launch {
            loader.ensureLoaded {
                started.complete(Unit)
                kotlinx.coroutines.awaitCancellation()
            }
            error("Detached view resumed")
        }
        started.await()
        attach.cancel()
        attach.join()
        var loads = 0
        loader.ensureLoaded { loads++ }
        assertEquals(1, loads)
    }
}
