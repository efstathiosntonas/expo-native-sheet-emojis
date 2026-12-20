package expo.community.modules.emojisheet

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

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
