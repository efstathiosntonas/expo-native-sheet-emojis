# expo-native-sheet-emojis

[![npm version](https://img.shields.io/npm/v/expo-native-sheet-emojis.svg)](https://www.npmjs.com/package/expo-native-sheet-emojis)

A fully native emoji picker bottom sheet for React Native. Built entirely in Swift (iOS) and Kotlin (Android) -- every interaction runs at 60+ FPS with zero bridge overhead.

## Highlights

- **1900+ emojis** across 9 categories (Unicode Emoji up to v16.0)
- **60+ FPS everywhere** -- native UICollectionView (iOS) and RecyclerView (Android) with no JS bridge involvement during scrolling, searching, or animations
- Fully native on both platforms -- no JavaScript emoji rendering, no web views, no React re-renders
- Search across 21 languages powered by [Unicode CLDR](https://cldr.unicode.org/) -- the industry-standard source for emoji annotations used by iOS, Android, and major platforms. Runs on a background thread to keep the UI thread free
- Bottom sheet with configurable snap points and smooth spring animations
- Skin tone selection with long-press gesture
- Frequently used tracking persisted across app launches
- Structured theming with light/dark presets and full custom theme support
- Configurable grid layout (columns, emoji size)
- Floating pill category bar (bottom) or inline strip (top)
- Expo config plugin for per-locale translation bundling -- English-only apps pay zero extra bundle size

## Demo

| iOS | Android |
|-|-|
| <video src="https://github.com/user-attachments/assets/26fa9d69-5bea-4335-936c-6a82d77c6047" width="300" /> | <video src="https://github.com/user-attachments/assets/6de07893-732b-40a0-8961-80f149c53e9e" width="300" /> |

## Installation

```bash
npx expo install expo-native-sheet-emojis
```

For bare workflow projects, run `npx expo prebuild` after installation.

For bare React Native projects, you must ensure that you have [installed and configured the `expo` package](https://docs.expo.dev/bare/installing-expo-modules/) before continuing.

```bash
yarn add expo-native-sheet-emojis
cd ios && pod install
```

## Quick Start

The imperative API presents a native bottom sheet and returns the selected emoji:

```typescript
import { EmojiSheetModule } from 'expo-native-sheet-emojis';

async function pickEmoji() {
  const result = await EmojiSheetModule.present({
    theme: 'dark',
    categoryBarPosition: 'top',
    layoutDirection: 'auto',
  });

  if (!result.cancelled) {
    console.log('Selected:', result.emoji);
  }
}
```

## Declarative Usage

Embed the emoji picker directly in your component tree:

```tsx
import { EmojiSheetView } from 'expo-native-sheet-emojis';

function MyComponent() {
  return (
    <EmojiSheetView
      style={{ flex: 1 }}
      theme="light"
      layoutDirection="auto"
      onEmojiSelected={(emoji, name, id) => console.log(emoji, name, id)}
      columns={7}
      showSearch={true}
    />
  );
}
```

## Theming

Use the built-in presets or provide a full custom theme object. Both `EmojiSheetModule.present()` and `EmojiSheetView` accept a theme name or a theme object. The exported `lightTheme` and `darkTheme` objects match the `'light'` and `'dark'` presets.

Theme colors accept any React Native color string, such as `'#RRGGBB'`, `'#RRGGBBAA'`, `'#RGB'`, `'rgba(0, 0, 0, 0.5)'` or `'black'`. They render the same on iOS and Android. A field with an invalid color uses its default.

```typescript
import { EmojiSheetModule, lightTheme, darkTheme } from 'expo-native-sheet-emojis';

// Preset themes
await EmojiSheetModule.present({ theme: 'dark' });
await EmojiSheetModule.present({ theme: lightTheme });

// Custom theme
await EmojiSheetModule.present({
  theme: {
    backgroundColor: '#1A1A2E',
    searchBarBackgroundColor: '#2A2F39',
    textColor: '#FFFFFF',
    textSecondaryColor: '#999999',
    accentColor: '#EA4578',
    dividerColor: '#3A3A4A',
  },
});
```

## Custom Hook Pattern

For apps that use the emoji picker in multiple places, extract a reusable hook to centralize theme, translations, and configuration:

```typescript
import { EmojiSheetModule } from 'expo-native-sheet-emojis';
import type { EmojiSheetPresentOptions, EmojiSheetResult } from 'expo-native-sheet-emojis';

export function useEmojiPicker() {
  // Pull your theme colors and i18n strings from your app's providers
  const theme = useAppTheme();
  const { t } = useTranslation();

  const present = async (
    overrides?: Partial<EmojiSheetPresentOptions>
  ): Promise<EmojiSheetResult> => {
    return EmojiSheetModule.present({
      theme: {
        accentColor: theme.colors.primary,
        backgroundColor: theme.colors.background,
        searchBarBackgroundColor: theme.colors.surface,
        textColor: theme.colors.text,
        textSecondaryColor: theme.colors.textSecondary,
        dividerColor: theme.colors.border,
      },
      translations: {
        searchPlaceholder: t('Search emoji'),
        noResultsText: t('No emojis found'),
        categoryNames: {
          frequently_used: t('Frequently Used'),
          smileys_emotion: t('Smileys & Emotion'),
          people_body: t('People & Body'),
          animals_nature: t('Animals & Nature'),
          food_drink: t('Food & Drink'),
          travel_places: t('Travel & Places'),
          activities: t('Activities'),
          objects: t('Objects'),
          symbols: t('Symbols'),
          flags: t('Flags'),
        },
      },
      excludeEmojis: ['pile_of_poo'],
      ...overrides,
    });
  };

  return { present };
}
```

Then use it anywhere with a single line:

```typescript
const emojiPicker = useEmojiPicker();

const result = await emojiPicker.present();
if (!result.cancelled) {
  console.log(result.emoji);
}
```

## Multilingual Search

English search keywords are always included (built into `emojis.json`). No additional setup is needed for English-only apps.

To enable search in additional languages, use the Expo config plugin to select which locale files to bundle. **Nothing is bundled by default** -- you opt in to the locales you need.

### Expo (managed or prebuild)

Configure the plugin in your `app.json` or `app.config.js`:

```json
{
  "plugins": [
    ["expo-native-sheet-emojis", { "searchLocales": ["es", "fr", "de", "ja"] }]
  ]
}
```

Then run `npx expo prebuild --clean`, and again after upgrading this package. The plugin copies only the selected locale files into your native bundles and records the selection for iOS in `Info.plist` under `ExpoNativeSheetEmojisSearchLocales`. Locale codes are case-sensitive and must match a file in the package's `translations/` directory (for example `"de"`, not `"DE"`); unknown codes are skipped with a warning.

### Bare React Native

**Android** requires no setup -- the module's Gradle build automatically copies all translation files at build time.

**iOS** requires a `pre_install` hook in your `Podfile`. This copies locale files into the module's `ios/translations` directory during `pod install`, and CocoaPods packages every `.json` file there into the module's `EmojiSheetTranslations` resource bundle:

**All locales:**
```ruby
pre_install do |installer|
  emoji_sheet_pod = File.join(__dir__, '..', 'node_modules', 'expo-native-sheet-emojis')
  source = File.join(emoji_sheet_pod, 'translations')
  target = File.join(emoji_sheet_pod, 'ios', 'translations')
  if File.directory?(source)
    FileUtils.mkdir_p(target)
    FileUtils.cp(Dir.glob(File.join(source, '*.json')), target)
  end
end
```

**Selected locales only:**
```ruby
pre_install do |installer|
  emoji_locales = ['es', 'fr', 'de', 'ja']
  emoji_sheet_pod = File.join(__dir__, '..', 'node_modules', 'expo-native-sheet-emojis')
  source = File.join(emoji_sheet_pod, 'translations')
  target = File.join(emoji_sheet_pod, 'ios', 'translations')
  if File.directory?(source)
    FileUtils.mkdir_p(target)
    files = emoji_locales.map { |l| File.join(source, "#{l}.json") }.select { |f| File.exist?(f) }
    FileUtils.cp(files, target)
  end
end
```

If you already have a `pre_install` block, add the emoji translation snippet inside it. Run `pod install` after updating.

### Supported Locales

`ca`, `cs`, `de`, `el`, `en`, `es`, `fi`, `fr`, `hi`, `hu`, `it`, `ja`, `ko`, `nl`, `pl`, `pt`, `ru`, `sv`, `tr`, `uk`, `zh`

**Bundle size impact:** The base emoji data (`emojis.json`) adds ~300KB to your app. Each locale file adds 64-185KB depending on the language (all 21 locales total ~2.3MB). Only bundle the locales your app actually needs.

### Custom Translations

You can create your own translation files for languages not included in the package, or override existing translations with custom keywords.

Each translation file is a JSON object mapping emoji characters to arrays of search keywords:

```json
{
  "\u2764\uFE0F": ["love", "heart", "red heart"],
  "\uD83D\uDE00": ["happy", "grin", "smile"],
  "\uD83D\uDC4D": ["thumbs up", "like", "approve"]
}
```

The keys are emoji characters (as Unicode strings) and the values are arrays of search keywords in your target language. The native search engine will match user input against these keywords.

**To add a custom translation:**

1. Create a `.json` file following the format above (e.g., `th.json` for Thai)
2. Place it in the native translations directory:
   - **iOS:** Copy it into `node_modules/expo-native-sheet-emojis/ios/translations/` from your `Podfile` `pre_install` hook (see [Bare React Native](#bare-react-native)) and run `pod install`
   - **Android:** Place in `android/app/src/main/assets/translations/`
3. The native code automatically picks up all `.json` files in the translations directory -- no code changes needed

**To generate a translation file from CLDR data:**

The repository includes a maintainer script that generates translation files from Unicode CLDR annotation data. It is not part of the npm package, so run it from a clone of the repository. It needs both CLDR annotation packages at version 48.0.0, which match the Unicode 16 emoji catalog:

```bash
npm install --prefix /tmp/emoji-cldr --ignore-scripts cldr-annotations-full@48.0.0 cldr-annotations-derived-full@48.0.0
node scripts/build-emoji-translations.mjs /tmp/emoji-cldr/node_modules
```

This produces per-locale files in `translations/` for all 21 supported languages. To add a language that CLDR supports, add its code to the `SUPPORTED_LOCALES` array in the script and to the locale list in `tests/emoji-translations.test.mjs`. The script checks every locale before it writes any file: it stops with an error if a CLDR file is missing or if a locale has no keywords for a catalog emoji. Regional CLDR locales such as `pt-PT` only contain the keywords that differ from their parent, so use the parent locale instead.

## API Reference

### EmojiSheetModule.present(options?)

Presents the emoji picker as a native bottom sheet. Returns a promise that resolves when the user selects an emoji or dismisses the sheet.

**Parameters:**

| Name | Type | Description |
|-|-|-|
| options | `EmojiSheetPresentOptions` | Optional configuration object |

**Returns:** `Promise<EmojiSheetResult>`

The result is a discriminated union:
- `{ emoji: string; name: string; id: string }` when an emoji is selected
- `{ cancelled: true }` when the sheet is dismissed without selection

Only one sheet is shown at a time. Calling `present()` while a sheet is open resolves the new call with `{ cancelled: true }`. Calling it while the previous sheet is closing (for example right after `dismiss()` without awaiting it) resolves the previous call and shows the new sheet. A JS reload removes an open sheet. Closing the iPad window that shows the sheet removes it and resolves the call with `{ cancelled: true }`.

### EmojiSheetModule.dismiss()

Programmatically dismisses the emoji picker sheet.

**Returns:** `Promise<void>`

### EmojiSheetModule.clearRecents()

Clears all frequently used emoji data.

**Returns:** `Promise<void>`

### EmojiSheetModule.clearSkinTonePreferences()

Clears all saved skin tone preferences.

**Returns:** `Promise<void>`

### EmojiSheetView

A declarative React component that renders the emoji picker inline.

**Props:**

| Prop | Type | Default | Description |
|-|-|-|-|
| onEmojiSelected | `(emoji: string, name: string, id: string) => void` | required | Called when an emoji is tapped |
| onDismiss | `() => void` | -- | Called once after each `onOpen` when the picker leaves the window or unmounts. A detach that lasts more than one main-loop turn while the component stays mounted (tab switch, a navigator that detaches inactive screens, `removeClippedSubviews`) also counts. |
| onOpen | `() => void` | -- | Called each time the picker is attached to a window, including when a detached picker comes back |
| theme | `EmojiSheetTheme \| 'dark' \| 'light' \| 'system'` | `'light'` | Theme configuration |
| translations | `EmojiSheetTranslations` | -- | Localized strings |
| layoutDirection | `'auto' \| 'ltr' \| 'rtl'` | `'auto'` | UI layout direction. `'auto'` follows the device locale; use `'ltr'` or `'rtl'` to force a direction. |
| categoryBarPosition | `'top' \| 'bottom'` | `'top'` | Position of the category tab bar |
| columns | `number` | `7` | Number of emoji columns in the grid |
| emojiSize | `number` | `32` | Emoji glyph size in points (sp on Android, so it follows the system font size). Rows are at least 48 tall and grow to 1.5× the rendered glyph |
| recentLimit | `number` | `30` | Maximum number of recently used emojis shown. Each selection trims the stored history to the newest 200 entries, or to the largest `recentLimit` plus excluded emoji count among mounted pickers when that is higher. |
| showSearch | `boolean` | `true` | Whether to show the search bar |
| showRecents | `boolean` | `true` | Whether to show the frequently used section |
| enableSkinTones | `boolean` | `true` | Whether to enable skin tone selection on long press |
| enableHaptics | `boolean` | `true` | Whether to trigger haptic feedback on emoji tap, long-press, and skin tone selection |
| enableAnimations | `boolean` | `false` | Scale animation on emoji tap. Mostly useful for the embedded `EmojiSheetView` since the imperative sheet dismisses on selection before the animation completes. |
| excludeEmojis | `string[]` | `[]` | Array of emoji IDs to exclude (e.g., `["pile_of_poo", "thumbs_down"]`) |

### EmojiSheetTheme

All theme fields with their purpose:

| Field | Type | Required | Description |
|-|-|-|-|
| backgroundColor | `string` | yes | Main background color of the picker |
| searchBarBackgroundColor | `string` | yes | Background color of the search input |
| textColor | `string` | yes | Primary text color |
| textSecondaryColor | `string` | yes | Secondary/label text color |
| searchTextColor | `string` | no | Text color inside the search input |
| placeholderTextColor | `string` | no | Placeholder text color in search |
| accentColor | `string` | yes | Accent color for highlights and active states |
| selectionColor | `string` | no | Background color for selected emoji |
| categoryIconColor | `string` | no | Default color for category bar icons |
| categoryActiveIconColor | `string` | no | Color for the active category icon |
| categoryActiveBackgroundColor | `string` | no | Background behind the active category icon |
| handleColor | `string` | no | Color of the sheet drag handle |
| dividerColor | `string` | yes | Color for divider lines |
| categoryBarBackgroundColor | `string` | no | Background of the category bar area. In bottom bar mode, iOS uses a blur material instead |
| backdropOpacity | `number` | no | Backdrop opacity behind the sheet when `backdropOpacity` is not set in the options. Defaults to `0.22` |

### EmojiSheetTranslations

| Field | Type | Description |
|-|-|-|
| searchPlaceholder | `string` | Placeholder text for the search input |
| noResultsText | `string` | Text shown when search yields no results |
| categoryNames | `Partial<Record<EmojiCategory, string>>` | Localized names for each category tab |
| accessibility | `EmojiSheetAccessibilityTranslations` | Localized screen reader labels and hints (see below) |

### EmojiSheetAccessibilityTranslations

Screen reader strings for VoiceOver and TalkBack. A missing or blank field uses the English default.

| Field | Default | Read for |
|-|-|-|
| dismissSheet | `'Dismiss emoji sheet'` | The sheet's drag handle (`present()` only) |
| dismissSheetHint | `'Double-tap to dismiss.'` (iOS), `'Double tap to dismiss.'` (Android) | Hint of the drag handle (`present()` only) |
| skinToneHint | `'Hold to select skin tone'` | Hint of emojis that support skin tones |
| clearSearch | `'Clear search'` | The search bar's clear button |
| skinToneDefault | `'Default skin tone'` | First option of the skin tone picker |
| skinToneLight | `'Light skin tone'` | Skin tone picker option |
| skinToneMediumLight | `'Medium-light skin tone'` | Skin tone picker option |
| skinToneMedium | `'Medium skin tone'` | Skin tone picker option |
| skinToneMediumDark | `'Medium-dark skin tone'` | Skin tone picker option |
| skinToneDark | `'Dark skin tone'` | Skin tone picker option |

Screen readers announce each emoji with the platform's own name for the emoji as displayed, in the user's system language, including the saved skin tone. Category headers in the grid are exposed as headings, and the category bar reports the selected category on both platforms. When the skin tone picker opens, VoiceOver focus moves to the current skin tone, and the two-finger scrub gesture closes the picker.

### EmojiSheetPresentOptions

| Field | Type | Default | Description |
|-|-|-|-|
| theme | `EmojiSheetTheme \| 'dark' \| 'light' \| 'system'` | `'light'` | Theme configuration |
| translations | `EmojiSheetTranslations` | -- | Localized UI strings |
| snapPoints | `[number, number]` | `[0.5, 1.0]` | Bottom sheet snap points as screen fractions |
| layoutDirection | `'auto' \| 'ltr' \| 'rtl'` | `'auto'` | UI layout direction. `'auto'` follows the device locale; use `'ltr'` or `'rtl'` to force a direction. |
| categoryBarPosition | `'top' \| 'bottom'` | `'top'` | Position of the category tab bar |
| columns | `number` | `7` | Number of columns in the emoji grid |
| emojiSize | `number` | `32` | Emoji glyph size in points (sp on Android). Rows grow to 1.5× the rendered glyph, minimum 48 |
| recentLimit | `number` | `30` | Max frequently used emojis. Stored history is trimmed as described for `EmojiSheetView`. |
| showSearch | `boolean` | `true` | Show the search bar |
| showRecents | `boolean` | `true` | Show the frequently used section |
| enableSkinTones | `boolean` | `true` | Enable skin tone long-press |
| enableHaptics | `boolean` | `true` | Haptic feedback on tap, long-press, and skin tone select |
| enableAnimations | `boolean` | `false` | Scale animation on emoji tap (mainly useful for embedded `EmojiSheetView`) |
| gestureEnabled | `boolean` | `true` | Allow swipe-down and backdrop-tap dismissal. When `false`, swiping up still expands the sheet, and the drag handle button, Android Back, the iOS VoiceOver escape gesture, emoji selection and `dismiss()` still close it |
| backdropOpacity | `number` | theme value | Opacity of the backdrop behind the sheet. Defaults to `0.4` for the dark theme and `0.22` for other themes |
| excludeEmojis | `string[]` | `[]` | Emoji IDs to hide from the picker |
| onOpen | `() => void` | -- | Called when the sheet becomes visible |

### EmojiSheetResult

A discriminated union type:

```typescript
type EmojiSheetResult =
  | { emoji: string; name: string; id: string; cancelled?: never }
  | { cancelled: true; emoji?: never; name?: never; id?: never };
```

## Category Bar Position

The category bar can be placed at the **top** or **bottom** of the picker.

- **Top** (default): The category icons appear directly below the search bar. This mirrors the layout used by most native platform emoji keyboards.
- **Bottom**: The category icons float in a rounded pill at the bottom of the sheet with a blur backdrop (iOS) or elevated shadow (Android). This layout is familiar to users of chat applications like Slack and Discord.

Set via `categoryBarPosition: 'top'` or `categoryBarPosition: 'bottom'` in the options.

## Layout Direction

The picker supports automatic and forced layout direction:

- `auto` (default): Follows the device locale/layout direction
- `ltr`: Forces a left-to-right layout
- `rtl`: Forces a right-to-left layout

This affects the search bar, category strip, sticky category headers, and overall picker chrome on both iOS and Android.

```typescript
await EmojiSheetModule.present({
  layoutDirection: 'rtl',
});
```

## Configuration Props

| Prop | Type | Default | Description |
|-|-|-|-|
| theme | `EmojiSheetTheme \| 'dark' \| 'light' \| 'system'` | `'light'` | Visual theme |
| translations | `EmojiSheetTranslations` | -- | Localized strings |
| snapPoints | `[number, number]` | `[0.5, 1.0]` | Sheet snap points |
| layoutDirection | `'auto' \| 'ltr' \| 'rtl'` | `'auto'` | UI layout direction |
| categoryBarPosition | `'top' \| 'bottom'` | `'top'` | Category bar placement |
| columns | `number` | `7` | Grid column count |
| emojiSize | `number` | `32` | Emoji glyph size (points/sp); rows grow to fit |
| recentLimit | `number` | `30` | Max recent emojis |
| showSearch | `boolean` | `true` | Show search bar |
| showRecents | `boolean` | `true` | Show recents section |
| enableSkinTones | `boolean` | `true` | Skin tone long-press |
| enableHaptics | `boolean` | `true` | Haptic feedback on interactions |
| enableAnimations | `boolean` | `false` | Scale animation on emoji tap (mainly useful for embedded `EmojiSheetView`) |
| excludeEmojis | `string[]` | `[]` | Emoji IDs to exclude |
| gestureEnabled | `boolean` | `true` | Swipe-down and backdrop-tap dismissal |
| backdropOpacity | `number` | theme value | Backdrop opacity. `0.4` for the dark theme, `0.22` for other themes |

## Companion: expo-native-emojis-popup

For quick emoji reactions (like message reaction trays), the companion module [expo-native-emojis-popup](https://github.com/efstathiosntonas/expo-native-emojis-popup) provides a fully native emoji reaction popup with long-press drag-to-select, hover labels, and spring animations.

Together they form a complete reaction system:

1. User long-presses a message/post -> `expo-native-emojis-popup` shows the quick reaction tray
2. User taps the plus button -> your app presents `expo-native-sheet-emojis` for the full emoji catalog
3. Selected emoji flows back into your reaction system

```typescript
import { EmojisPopupModule } from 'expo-native-emojis-popup';
import { EmojiSheetModule } from 'expo-native-sheet-emojis';

const result = await EmojisPopupModule.show({
  anchorId: 'message:42',
  items: [
    { emoji: '❤️', emoji_name: 'Red Heart', id: 'heart' },
    { emoji: '👍', emoji_name: 'Thumbs Up', id: 'thumbsup' },
    { emoji: '😂', emoji_name: 'Face with Tears of Joy', id: 'laugh' },
  ],
  plusEnabled: true,
});

if (result.type === 'plus') {
  // Open the full emoji picker
  const sheetResult = await EmojiSheetModule.present({ theme: 'dark' });
  if (!sheetResult.cancelled) {
    handleReaction(sheetResult.emoji);
  }
} else if (result.type === 'select') {
  handleReaction(result.id);
}
```

## LLM / AI Agent Reference

If you're an AI agent or using an LLM to integrate this module, see [llms.txt](https://raw.githubusercontent.com/efstathiosntonas/expo-native-sheet-emojis/refs/heads/main/llms.txt) for a concise, structured reference with all types, APIs, and usage patterns.

## Contributing

Contributions are welcome! Please read the [contributing guide](CONTRIBUTING.md) before submitting a pull request.

## License

MIT
