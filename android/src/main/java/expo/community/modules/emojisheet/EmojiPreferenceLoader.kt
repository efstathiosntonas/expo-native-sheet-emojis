package expo.community.modules.emojisheet

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

// Catalog publication and clears must both await the first disk read. Only readiness is
// cached: a delayed load must never publish an old snapshot over a later clear or tap.
internal class EmojiPreferenceLoader {
    private val mutex = Mutex()
    @Volatile private var ready = false

    suspend fun ensureLoaded(load: suspend () -> Unit) {
        if (ready) return
        mutex.withLock {
            if (ready) return
            withContext(Dispatchers.IO) { load() }
            ready = true
        }
    }
}
