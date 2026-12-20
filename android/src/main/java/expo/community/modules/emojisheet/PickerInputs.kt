package expo.community.modules.emojisheet

internal object PickerInputs {
    // GridLayoutManager allocates an array per span and requires at least one.
    fun columns(value: Int? = null): Int = value?.takeIf { it in 1..100 } ?: 7

    fun emojiSize(value: Float? = null): Float = value?.takeIf { it.isFinite() && it > 0 } ?: 32f

    fun recentLimit(value: Int? = null): Int = value?.coerceAtLeast(0) ?: 30

    fun showSearch(value: Boolean? = null): Boolean = value ?: true

    fun showRecents(value: Boolean? = null): Boolean = value ?: true

    fun enableSkinTones(value: Boolean? = null): Boolean = value ?: true

    fun enableHaptics(value: Boolean? = null): Boolean = value ?: true

    fun gestureEnabled(value: Boolean? = null): Boolean = value ?: true

    fun enableAnimations(value: Boolean? = null): Boolean = value ?: false

    fun categoryBarPosition(value: String? = null): String = value ?: "top"

    fun categoryNames(value: Any?): Map<String, String>? {
        val entries = (value as? Map<*, *>)?.entries ?: return null
        return entries.associate { (key, name) ->
            (key as? String ?: return null) to (name as? String ?: return null)
        }
    }
}
