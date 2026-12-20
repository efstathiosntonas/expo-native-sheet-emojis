# Contributing

Thanks for your interest in contributing to expo-native-sheet-emojis! Pull requests are welcome.

## Getting Started

1. Fork and clone the repository
2. Install dependencies: `yarn install`
3. Set up the example app:
   ```bash
   cd example
   yarn install
   npx expo prebuild --clean
   npx expo run:ios   # or run:android
   ```
4. Make your changes in the `src/`, `ios/`, or `android/` directories
5. Test on both platforms before submitting

## Commit Convention

This project follows [Conventional Commits](https://www.conventionalcommits.org/). All commit messages must follow this format:

```
<type>(<scope>): <description>

[optional body]
```

Lefthook enforces this automatically on commit.

### Types

| Type | Description |
|-|-|
| feat | A new feature |
| fix | A bug fix |
| docs | Documentation changes |
| style | Code style changes (formatting, no logic change) |
| refactor | Code refactoring (no feature or bug fix) |
| perf | Performance improvements |
| test | Adding or updating tests |
| chore | Build process, tooling, or dependency updates |

### Examples

```
feat(ios): add haptic feedback on emoji selection
fix(android): resolve search bar focus crash on API 28
docs: update theming guide with custom color examples
chore: bump expo-modules-core to 55.0.20
```

## Pull Request Guidelines

- Keep PRs focused on a single change
- Include a clear description of what changed and why
- Test on both iOS and Android
- Follow the existing code style
- Update the README if your change affects the public API
- Add yourself to the contributors list if you'd like

## Pre-commit Hooks

This project uses [Lefthook](https://github.com/evilmartians/lefthook) for git hooks. They are installed automatically on `yarn install`. The hooks run:

- **pre-commit**: ESLint, Prettier check, and TypeScript typecheck on staged files
- **commit-msg**: Conventional commit format validation

## Project Structure

```
src/           TypeScript layer (module, types, view, themes)
ios/           Swift native code (UIKit)
android/       Kotlin native code
plugin/        Expo config plugin (locale file copying)
translations/  Per-locale search keyword files (generated from CLDR)
scripts/       Maintainer scripts for emoji data generation
example/       Expo example app for development
```

## Native Development

- **iOS**: Swift, UIKit, UICollectionViewCompositionalLayout
- **Android**: Kotlin, RecyclerView, BottomSheetDialog

Both platforms use the Expo Modules API for bridging. The module name is `EmojiSheet` and the internal class prefix is `EmojiSheet*`.

## Running the Example

The example app is a full Expo SDK 55 project. It requires a native build (not Expo Go) since this is a native module:

```bash
cd example
yarn install
npx expo prebuild --clean
npx expo run:ios
# or
npx expo run:android
```

## Running the Tests

Run every command from the repository root. Each test target is a small executable that exits with a non-zero status when a check fails. No simulator or emulator is needed.

### JavaScript

The config plugin test loads the compiled plugin, so build it first:

```bash
yarn build:plugin
node --test tests/*.test.mjs tests/*.test.cjs
```

### Swift (Foundation)

```bash
swiftc ios/EmojiCompatibility.swift tests/EmojiCompatibilityTests.swift -o /tmp/EmojiCompatibilityTests && /tmp/EmojiCompatibilityTests
swiftc ios/EmojiGridMetrics.swift tests/EmojiGridMetricsTests.swift -o /tmp/EmojiGridMetricsTests && /tmp/EmojiGridMetricsTests
swiftc ios/EmojiKeyboardInset.swift tests/EmojiKeyboardInsetTests.swift -o /tmp/EmojiKeyboardInsetTests && /tmp/EmojiKeyboardInsetTests
swiftc ios/EmojiLabels.swift tests/EmojiLabelsTests.swift -o /tmp/EmojiLabelsTests && /tmp/EmojiLabelsTests
swiftc ios/EmojiRecents.swift ios/EmojiSkinTonePreferences.swift tests/EmojiRecentsTests.swift -o /tmp/EmojiRecentsTests && /tmp/EmojiRecentsTests
swiftc ios/EmojiSearch.swift tests/EmojiSearchTests.swift -o /tmp/EmojiSearchTests && /tmp/EmojiSearchTests
swiftc ios/EmojiSheetGestures.swift tests/EmojiSheetGestureTests.swift -o /tmp/EmojiSheetGestureTests && /tmp/EmojiSheetGestureTests
swiftc ios/EmojiSheetPresentationGate.swift tests/EmojiSheetPresentationGateTests.swift -o /tmp/EmojiSheetPresentationGateTests && /tmp/EmojiSheetPresentationGateTests
swiftc ios/EmojiSkinTonePreferences.swift tests/EmojiSkinTonePreferencesTests.swift -o /tmp/EmojiSkinTonePreferencesTests && /tmp/EmojiSkinTonePreferencesTests
swiftc ios/EmojiTranslations.swift tests/EmojiTranslationsTests.swift -o /tmp/EmojiTranslationsTests && /tmp/EmojiTranslationsTests
swiftc ios/PickerInputs.swift tests/PickerInputsTests.swift -o /tmp/PickerInputsTests && /tmp/PickerInputsTests
swiftc ios/SkinTonePopoverRules.swift tests/SkinTonePopoverRulesTests.swift -o /tmp/SkinTonePopoverRulesTests && /tmp/SkinTonePopoverRulesTests
```

### Swift (UIKit, through Mac Catalyst)

These tests need macOS with Xcode:

```bash
support="$(xcrun --sdk macosx --show-sdk-path)/System/iOSSupport"
target="$(uname -m)-apple-ios15.1-macabi"
xcrun --sdk macosx swiftc -target "$target" -Fsystem "$support/System/Library/Frameworks" -I "$support/usr/include" -L "$support/usr/lib" \
  ios/EmojiSheetTheme.swift \
  tests/EmojiSheetThemeTests.swift -o /tmp/EmojiSheetThemeTests && /tmp/EmojiSheetThemeTests
xcrun --sdk macosx swiftc -target "$target" -Fsystem "$support/System/Library/Frameworks" -I "$support/usr/include" -L "$support/usr/lib" \
  ios/EmojiCategoryStrip.swift ios/EmojiSheetTheme.swift ios/EmojiLabels.swift \
  tests/EmojiCategoryStripTests.swift -o /tmp/EmojiCategoryStripTests && /tmp/EmojiCategoryStripTests
xcrun --sdk macosx swiftc -target "$target" -Fsystem "$support/System/Library/Frameworks" -I "$support/usr/include" -L "$support/usr/lib" \
  ios/EmojiSearchBar.swift ios/EmojiSheetTheme.swift ios/EmojiLabels.swift \
  tests/EmojiSearchBarTests.swift -o /tmp/EmojiSearchBarTests && /tmp/EmojiSearchBarTests
xcrun --sdk macosx swiftc -target "$target" -Fsystem "$support/System/Library/Frameworks" -I "$support/usr/include" -L "$support/usr/lib" \
  ios/EmojiGridView.swift ios/EmojiGridMetrics.swift ios/EmojiSheetTheme.swift ios/EmojiLabels.swift ios/EmojiRecents.swift ios/EmojiSkinTonePreferences.swift ios/EmojiSkinTonePicker.swift ios/SkinTonePopoverRules.swift ios/EmojiSheetGestures.swift ios/PickerInputs.swift \
  tests/EmojiGridHeaderLayoutTests.swift -o /tmp/EmojiGridHeaderLayoutTests && /tmp/EmojiGridHeaderLayoutTests
```

### Kotlin

`tests/PickerInputsTests.kt` runs on the JVM without Android. Android Studio bundles `kotlinc` in `/Applications/Android Studio.app/Contents/plugins/Kotlin/kotlinc/bin`.

```bash
kotlinc android/src/main/java/expo/community/modules/emojisheet/PickerInputs.kt tests/PickerInputsTests.kt -include-runtime -d /tmp/PickerInputsTests.jar && java -jar /tmp/PickerInputsTests.jar
```

## Generating Translation Files

Translation files are generated from Unicode CLDR annotation data. The script needs both CLDR annotation packages at version 48.0.0, which matches the Unicode 16 emoji catalog:

```bash
npm install --prefix /tmp/emoji-cldr --ignore-scripts cldr-annotations-full@48.0.0 cldr-annotations-derived-full@48.0.0
node scripts/build-emoji-translations.mjs /tmp/emoji-cldr/node_modules
```

This produces per-locale JSON files in `translations/`.

## Updating Emoji Data

`scripts/update-emoji-data.mjs` refreshes the skin tone variants in the manually maintained iOS catalog (`ios/emojis.json`), then syncs the Android copy. It downloads the Unicode 16 `emoji-test.txt` unless you give it a local copy:

```bash
node scripts/update-emoji-data.mjs [path/to/emoji-test.txt]
```

## Questions?

Open an issue on GitHub for bugs, feature requests, or questions.
