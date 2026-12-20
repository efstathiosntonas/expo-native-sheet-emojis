# Changelog

## [2.2.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v2.1.3...v2.2.0) (2026-12-20)

### Features

* Localize screen reader strings with the new `translations.accessibility` option, and let screen readers read emoji in the system language. Section headers are announced as headings. ([#46](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/46))
* `<EmojiSheetView>` accepts theme objects, and colors such as `'black'`, `'#fff'` and `rgb()` work the same on iOS and Android. ([#42](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/42))

### Bug Fixes

* Android: a `categoryNames` map with non-string values no longer crashes; it falls back to the default names like iOS. Embedded pickers no longer rebuild on every re-render. ([#39](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/39))
* Snap points are honored, and swipe, backdrop and Back dismissal work the same on iOS and Android. ([#40](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/40))
* Presenting while a sheet closes, reloading JS with a sheet open, and presenting over an open keyboard now settle correctly. ([#41](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/41))
* Search ranks exact localized keywords above partial matches, and the keyboard search key runs the search. ([#43](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/43))
* iOS loads only the search locales selected in the config plugin. The plugin warns about and skips unknown locale codes. ([#44](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/44))
* Grid rows grow with `emojiSize` and the system font scale, and grid refreshes do less work. ([#45](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/45))
* iOS: pinned section headers span the full grid width, so no strips show at the edges on iOS 26. ([#47](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/47))
* Android: the skin tone picker shows emoji at full color. ([#51](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/51))

### Refactoring

* Every option default is read from one place per platform. ([#48](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/48), [#49](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/49))

### Chores

* Removed code comments from the module source. The TypeScript types no longer include JSDoc; the README documents every option. Test commands are now in CONTRIBUTING.md. ([#50](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/50))
* Upgraded Yarn to 4.19.0.

Run `npx expo prebuild` and rebuild your native app to pick up the iOS and Android fixes and the new locale packaging.

## [2.1.3](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v2.1.2...v2.1.3) (2026-12-19)

### Bug Fixes

* Keep supported emoji visible on iOS 26 and later. Preserve valid skin tones and distinguish the `#` and `*` keycaps. ([#28](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/28), [#35](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/35))
* Restore missing localized search terms and bundle only the search locales selected in the Expo config plugin. ([#29](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/29), [#30](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/30))
* Handle invalid layout, color and history options consistently. ([#31](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/31))
* Deliver open and dismissal callbacks to the right picker. Keep scrolling, snap points and keyboard insets in sync. ([#32](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/32), [#33](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/33))
* Refresh search results, category highlighting, accessibility labels and embedded pickers when options change. ([#34](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/34))
* Keep recent emoji and saved skin tones in sync across open pickers. ([#36](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/36))
* Respect Android insets in the example app and update open pickers when the system appearance changes. ([#37](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/37), [#38](https://github.com/efstathiosntonas/expo-native-sheet-emojis/pull/38))

Rebuild your native app to pick up the iOS and Android fixes.

## [2.1.2](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v2.1.1...v2.1.2) (2026-07-09)

### Bug Fixes

* **types:** add 'search_results' to EmojiSheetCategory type ([9096c28](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/9096c28a05d6a9b1a247891001ea46f002be1edc))

### Chores

* updated packages ([ca864b0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/ca864b0c6c4fdba630a50e516b5d81e2ebbaf485))

## [2.1.1](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v2.1.0...v2.1.1) (2026-06-29)

### Bug Fixes

* **android:** degrade gracefully when emoji data fails to load ([316a385](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/316a385ed649fa16819c2a1165e1388fa3be0036))
* **android:** don't swallow emoji taps during sheet expansion ([05fdb40](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/05fdb40e2055db107df5ee49be28e721f5b1a1ae))
* **android:** guard against concurrent emoji sheet present() calls ([18f2571](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/18f2571facf58869d8fd17c5caeef70c3e9a7ea7))
* **android:** keep inline emoji grid stable on search-hide and reattach ([3cf9d98](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/3cf9d98a103c8773d4b15f162096341cf13453d5))
* **android:** make bottom category bar layout idempotent ([bd8545b](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/bd8545bf93f4abb39548b4c9d4baaa8b408302ff))
* **android:** parse 8-digit hex colors as RRGGBBAA to match iOS ([f56c2d9](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/f56c2d9db7b867c0785e23dc98c8c01534c41f74)), closes [#AARRGGBB](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/AARRGGBB) [#00000080](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/00000080)
* **android:** restart coroutine scope when inline view reattaches ([fa67fd3](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/fa67fd3827338a1a6f7172234e610014d1ad526e))
* debounce inline view detach before emitting onDismiss ([c49d997](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/c49d9972a2c35c92fe975696e1a762646558bdf0))
* emit onDismiss when inline EmojiSheetView unmounts ([b97f0ea](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/b97f0ea9485dd5d8976145fcc36b42fda9043c45))
* **ios:** scroll category headers to correct offset ([869b53b](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/869b53b9352cadea12bb9055850c2d926336deaa))
* **ios:** scroll category to its real top despite pinned headers ([8f73f41](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/8f73f41f67e9c5fed478486b31e4b5bb95b05ca9))
* rebuild inline emoji view when declarative props change ([03eb000](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/03eb000b2a0ad2e81f38d813549a65c299be6112))
* **view:** coerce non-string themes before crossing native boundary ([9ca24ea](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/9ca24ea42d66efdc24710991cd6dff82e9a00016))
* **view:** narrow inline EmojiSheetView theme prop to string themes ([1a54a70](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/1a54a702c795ee5d22f4aa77275b5492faaf3aac))

### Performance

* **android:** warm frequently-used prefs off the main thread ([184e888](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/184e888fb9d1be0e1e1e035150012c92ce2b4f1e))

### Refactoring

* **ios:** remove dead code in emoji view ([4601733](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/46017338076acca1ce47329512f08904bb144237))

## [2.1.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v2.0.4...v2.1.0) (2026-05-14)

### Features

* improve emoji sheet accessibility and dismiss UX ([#25](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/25)) ([ddd0d12](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/ddd0d1247ed7e92bb64e4769e560ccbeba57b248))

## [2.0.4](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v2.0.2...v2.0.4) (2026-05-12)

### Bug Fixes

* align emoji sheet keyboard and snap behavior ([#24](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/24)) ([ba815d1](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/ba815d125d164de0613cf5e1a063da9f469cd134))
* prevent duplicate emoji sheet presentations and resolve stale overlay window ([#22](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/22)) ([a2a43bc](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/a2a43bc7f2c4d320176df64ae2da562e5b1f0015))
* prevent RTL category bar flicker on iOS ([#23](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/23)) ([02058b2](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/02058b22c03b65331c4364d8032556308e3bce5a))
* set explicit height for embedded container example ([a28fd6e](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/a28fd6ea3cc9ffa859a83c2e1075d5403e53d563))

## [2.0.3](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v2.0.2...v2.0.3) (2026-05-12)

### Bug Fixes

* align emoji sheet keyboard and snap behavior ([#24](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/24)) ([ba815d1](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/ba815d125d164de0613cf5e1a063da9f469cd134))
* prevent duplicate emoji sheet presentations and resolve stale overlay window ([#22](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/22)) ([a2a43bc](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/a2a43bc7f2c4d320176df64ae2da562e5b1f0015))
* prevent RTL category bar flicker on iOS ([#23](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/23)) ([02058b2](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/02058b22c03b65331c4364d8032556308e3bce5a))
* set explicit height for embedded container example ([a28fd6e](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/a28fd6ea3cc9ffa859a83c2e1075d5403e53d563))

## [2.0.2](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v2.0.1...v2.0.2) (2026-04-18)

### Bug Fixes

* skin tone picker positioning on iOS and Android (RTL + z-index) ([#21](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/21)) ([02d1528](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/02d15282adc8a52b7bf0572dd2131e5822d2352e))

### Documentation

* add expo-native-emojis-popup integration guide to README and llms.txt ([12b2c40](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/12b2c40bfe686ec35bf24da092eea171210fb7ff))
* remove redundant Related Projects section ([70229a4](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/70229a4e55678e9072e2517fcd2c0b7b9d46149b))
* removed redundant 60FPS ([1f27df1](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/1f27df14368b281c75e42646e3aa22021bfc5571))

### Chores

* removed email from package.json ([600b17b](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/600b17bde99d170c2daf54ab8681f8fef6f5352c))

## [2.0.1](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v2.0.0...v2.0.1) (2026-03-23)

### Chores

* **pkg:** exclude android assets translations from npm publish ([#20](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/20)) ([7f09a63](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/7f09a63c433c7b00695826f4dbb51b492ef59aae))

## [2.0.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.9.0...v2.0.0) (2026-03-23)

### Features

* name/id in result, onOpen callback, accessibility hints, iOS translation bundling fix ([#19](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/19)) ([cf2831c](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/cf2831c254d5181b11694b9fad04cac9147c0028))

## [1.10.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.9.0...v1.10.0) (2026-03-23)

### Features

* name/id in result, onOpen callback, accessibility hints, iOS translation bundling fix ([#19](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/19)) ([cf2831c](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/cf2831c254d5181b11694b9fad04cac9147c0028))

## [1.9.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.8.1...v1.9.0) (2026-03-23)

### Features

* concurrency modernization, enableAnimations prop, and review fixes ([#18](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/18)) ([cd72e27](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/cd72e27e133aa06584f2f739b4a6df290e3e02ad))

## [1.8.1](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.8.0...v1.8.1) (2026-03-23)

### Bug Fixes

* **android:** restore clear button taps ([e334723](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/e3347236677508c7502db85fe754ddf6422bed42))

### Documentation

* **readme:** document layoutDirection support ([2fd33f9](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/2fd33f9fc570bbe12da7c13b643a81c8e268e728))

## [1.8.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.7.0...v1.8.0) (2026-03-23)

### Features

* add layoutDirection prop for RTL support ([#16](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/16)) ([7755b0b](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/7755b0b47345265cbb3ffefa89fdc6c2816eb90d))

## [1.7.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.6.0...v1.7.0) (2026-03-23)

### Features

* add onDismiss event to declarative EmojiSheetView component ([#15](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/15)) ([6646551](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/6646551509828a143e042b0993ef4bff031ddfc8))
* **android:** add sticky section headers to match iOS behavior ([#12](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/12)) ([a930462](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/a930462606fffc68e8ea292c28218881cb9c3ab2))

### Bug Fixes

* **android:** clamp sticky header translation to prevent upward jump ([#14](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/14)) ([1ad4331](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/1ad43312b6bf8bb9ad8298f926b30c904e491a2b))
* **android:** replace legacy search icon with Material Design vector ([#11](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/11)) ([7ac9e21](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/7ac9e21c82d069b5ffa8322f2810ccc4847b2516))

### Chores

* **android:** bump material library to 1.12.0 ([#13](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/13)) ([30326c9](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/30326c984077611dfed63933b2e4fc0cb05413eb))

## [1.6.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.4.0...v1.6.0) (2026-03-23)

### Features

* add scale animation on emoji tap ([#9](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/9)) ([037368d](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/037368d01a4123f334032e9205e5de85d55777b3))

### Bug Fixes

* **ios:** replace deprecated UIScreen.main.scale with 0.5pt hairline ([#10](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/10)) ([1ae1448](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/1ae14489e45c08a7f628c6a73ddd795a223ec6ee))

## [1.5.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.4.0...v1.5.0) (2026-03-23)

### Features

* add scale animation on emoji tap ([#9](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/9)) ([037368d](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/037368d01a4123f334032e9205e5de85d55777b3))

### Bug Fixes

* **ios:** replace deprecated UIScreen.main.scale with 0.5pt hairline ([#10](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/10)) ([1ae1448](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/1ae14489e45c08a7f628c6a73ddd795a223ec6ee))

## [1.4.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.3.0...v1.4.0) (2026-03-23)

### Features

* add 'system' theme option that follows device dark mode ([#7](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/7)) ([eff3c62](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/eff3c62c8474226f5f9ff348fcfa4cfdf8cfa70a))
* add clearRecents() and clearSkinTonePreferences() APIs ([#8](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/8)) ([11eaa68](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/11eaa68b2f5aaa3af0b2162c4a3a1e8f4b5f5c1d))

## [1.3.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.2.1...v1.3.0) (2026-03-23)

### Features

* add enableHaptics prop for configurable haptic feedback ([#6](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/6)) ([e803a70](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/e803a70e18d8ff5d865cef7dd8305d334c0d0a22))

## [1.2.1](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.2.0...v1.2.1) (2026-03-23)

### Bug Fixes

* **android:** replace deprecated SOFT_INPUT_ADJUST_RESIZE with WindowInsetsCompat ([#5](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/5)) ([6e05a4f](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/6e05a4f8bebfcd88d4e0b27212945dccb674096a))

### Chores

* **android:** bump default compile/target SDK to 35, min to 24 ([#4](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/4)) ([061d12d](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/061d12d1ba69e651dd524abccb60b36e91649c81))

## [1.2.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.1.0...v1.2.0) (2026-03-23)

### Features

* **android:** add emoji2 dependency for backward-compatible rendering ([#3](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/3)) ([67b3106](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/67b3106251e613606a4aa8c8b295311ca165c83d))

### Bug Fixes

* **android:** filter emojis by OS-supported Unicode version ([#2](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/2)) ([7c70248](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/7c70248d5db3cafb2f607d3d23ebcf5e0f47ef47))
* **ios:** filter emojis by OS-supported Unicode version ([#1](https://github.com/efstathiosntonas/expo-native-sheet-emojis/issues/1)) ([caa3432](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/caa343242a2f56ec89d365155314b4bd550c4184))

## [1.1.0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.0.3...v1.1.0) (2026-03-19)

### Features

* added a11y support ([f180335](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/f180335b40cb013e0162eb9c7b35221ac1ff7407))

## [1.0.3](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.0.2...v1.0.3) (2026-03-18)

### Chores

* adjust debounce timer to 500ms on both iOS and Android ([072211d](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/072211d35acc78705c88d92ff41ff76c910a83df))

## [1.0.2](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/v1.0.1...v1.0.2) (2026-03-18)

### Chores

* add release-it hook to update podspec version after bump ([d727f54](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/d727f541464d7fd25f418b3784eb165482725a9f))
* bump podspec version to 1.0.1 ([460e788](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/460e7880c3b1a984c6fef6188db238c8f76052e6))
* bump podspec version to 1.0.1 ([9eab822](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/9eab8224f809e57e31fae92de38af554debadded))
* took out the garbage from npm package ([1a91d1a](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/1a91d1a80a8edb46285b9602ed5cb06be8a07d12))
* update README for bare React Native setup instructions ([f97cf99](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/f97cf9931480d3be1706a31c9e9c355adb1fbbd1))

## [1.0.1](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/1.0.0...v1.0.1) (2026-03-18)

### Chores

* add release-it configuration for automated releases ([ae8d4dc](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/ae8d4dc2602aa4ed058c944f605f0e9966ad173c))
* remove translations from native folders ([13242dc](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/13242dcfc3acd4a592251e46b8642819facac27e))
* streamline multilingual setup ([29712fd](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/29712fd9195b6ae2cb0bf4a406002b273f0078d5))
* update podspec homepage URL ([660565c](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/660565c11d2d1902e30b1e0e4522e43e58ccdc0c))
* update Yarn install state ([715cf92](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/715cf92c951ddb9614051c4536500093f4108c6d))

### CI

* switch publish trigger to manual and remove unused env token ([a3b780d](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/a3b780d3bae9b0cfe1e810fbb5824ddf480cd9a5))

## 1.0.0 (2026-03-18)

### Documentation

* add structured reference for AI agents in llms.txt ([cd20b13](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/cd20b1355649e5d65e9b0439794398a3f6b88cd6))
* added hook example ([580857e](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/580857edc89acda89d775c64226f6499cdc87289))
* clarify bundle size impact and locale selection in README ([7248fc0](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/7248fc0b0f0dd3c9e4caa40a432138e729c23454))

### Chores

* initial commit ([5c6004b](https://github.com/efstathiosntonas/expo-native-sheet-emojis/commit/5c6004b359854bad3aacd50c2706fdc7563f88c7))

## [1.0.3](https://github.com/efstathiosntonas/expo-native-sheet-emojis/compare/1.0.0...v1.0.3) (2026-03-18)

## 1.0.0 (2026-03-18)
