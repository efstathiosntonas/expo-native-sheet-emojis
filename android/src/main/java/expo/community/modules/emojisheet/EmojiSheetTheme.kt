package expo.community.modules.emojisheet

import android.content.res.Configuration

data class EmojiSheetTheme(
    val backgroundColor: Int,
    val searchBarBackgroundColor: Int,
    val textColor: Int,
    val textSecondaryColor: Int,
    val dividerColor: Int,
    val accentColor: Int,
    val categoryIconColor: Int = textSecondaryColor,
    val categoryActiveIconColor: Int = accentColor,
    val categoryActiveBackgroundColor: Int = dividerColor,
    val handleColor: Int = LIGHT_HANDLE_COLOR,
    val categoryBarBackgroundColor: Int = backgroundColor,
    val searchTextColor: Int? = null,
    val placeholderTextColor: Int? = null,
    val selectionColor: Int? = null,
    val defaultBackdropOpacity: Float = LIGHT_BACKDROP_OPACITY
) {
    companion object {
        const val LIGHT_HANDLE_COLOR = 0xFFB8B8B8.toInt()
        const val LIGHT_BACKDROP_OPACITY = 0.22f

        val dark = EmojiSheetTheme(
            backgroundColor = 0xFF1A1A2E.toInt(),
            searchBarBackgroundColor = 0xFF2A2F39.toInt(),
            textColor = 0xFFFFFFFF.toInt(),
            textSecondaryColor = 0x99FFFFFF.toInt(),
            dividerColor = 0x26FFFFFF.toInt(),
            accentColor = 0xFFEA4578.toInt(),
            categoryIconColor = 0x80FFFFFF.toInt(),
            handleColor = 0xFF808080.toInt(),
            defaultBackdropOpacity = 0.4f
        )

        val light = EmojiSheetTheme(
            backgroundColor = 0xFFFFFFFF.toInt(),
            searchBarBackgroundColor = 0xFFF0F0F0.toInt(),
            textColor = 0xFF000000.toInt(),
            textSecondaryColor = 0x80000000.toInt(),
            dividerColor = 0xFFE0E0E0.toInt(),
            accentColor = 0xFFEA4578.toInt(),
            categoryIconColor = 0x80000000.toInt()
        )

        fun fromName(name: String, uiMode: Int = Configuration.UI_MODE_NIGHT_UNDEFINED): EmojiSheetTheme {
            val night = uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
            return if (name == "dark" || (name == "system" && night)) dark else light
        }

        fun custom(values: Map<String, Any?>): EmojiSheetTheme {
            fun color(key: String) = parseColor(values[key] as? String)
            val base = EmojiSheetTheme(
                backgroundColor = color("backgroundColor") ?: light.backgroundColor,
                searchBarBackgroundColor = color("searchBarBackgroundColor") ?: light.searchBarBackgroundColor,
                textColor = color("textColor") ?: light.textColor,
                textSecondaryColor = color("textSecondaryColor") ?: light.textSecondaryColor,
                dividerColor = color("dividerColor") ?: light.dividerColor,
                accentColor = color("accentColor") ?: light.accentColor,
                searchTextColor = color("searchTextColor"),
                placeholderTextColor = color("placeholderTextColor"),
                selectionColor = color("selectionColor"),
                defaultBackdropOpacity = backdropOpacity(values["backdropOpacity"]) ?: light.defaultBackdropOpacity
            )
            return base.copy(
                categoryIconColor = color("categoryIconColor") ?: base.categoryIconColor,
                categoryActiveIconColor = color("categoryActiveIconColor") ?: base.categoryActiveIconColor,
                categoryActiveBackgroundColor = color("categoryActiveBackgroundColor")
                    ?: base.categoryActiveBackgroundColor,
                handleColor = color("handleColor") ?: base.handleColor,
                categoryBarBackgroundColor = color("categoryBarBackgroundColor") ?: base.categoryBarBackgroundColor
            )
        }

        fun parseColor(value: String?): Int? {
            val hex = value?.trim() ?: return null
            if (!hex.startsWith("#")) return null
            val digits = hex.substring(1)
            if (digits.length != 6 && digits.length != 8) return null
            if (!digits.all { it in '0'..'9' || it in 'a'..'f' || it in 'A'..'F' }) return null
            val parsed = digits.toLong(16)
            val rgba = if (digits.length == 6) (parsed shl 8) or 0xFF else parsed
            return (((rgba and 0xFF) shl 24) or (rgba ushr 8)).toInt()
        }

        fun backdropOpacity(value: Any?): Float? {
            val opacity = (value as? Number)?.toFloat() ?: return null
            if (!opacity.isFinite()) return null
            return opacity.coerceIn(0f, 1f)
        }
    }
}
