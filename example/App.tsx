import React, { useState } from 'react';
import {
  Appearance,
  View,
  Text,
  TouchableOpacity,
  StyleSheet,
  ScrollView,
  TextInput,
  DevSettings,
  useColorScheme,
} from 'react-native';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import {
  EmojiSheetModule,
  EmojiSheetView,
  lightTheme,
  darkTheme,
  type EmojiSheetAccessibilityTranslations,
  type EmojiSheetPresentOptions,
} from 'expo-native-sheet-emojis';

const frenchAccessibility: EmojiSheetAccessibilityTranslations = {
  dismissSheet: 'Fermer le sélecteur d’emoji',
  dismissSheetHint: 'Touchez deux fois pour fermer.',
  skinToneHint: 'Maintenez pour choisir le teint',
  clearSearch: 'Effacer la recherche',
  skinToneDefault: 'Teint par défaut',
  skinToneLight: 'Teint clair',
  skinToneMediumLight: 'Teint moyennement clair',
  skinToneMedium: 'Teint moyen',
  skinToneMediumDark: 'Teint moyennement foncé',
  skinToneDark: 'Teint foncé',
};

export default function App() {
  return (
    <SafeAreaProvider>
      <EmojiSheetExample />
    </SafeAreaProvider>
  );
}

function EmojiSheetExample() {
  const systemScheme = useColorScheme();
  const [themeMode, setThemeMode] = useState<'light' | 'dark' | 'system'>('system');
  const [layoutDirection, setLayoutDirection] = useState<'auto' | 'ltr' | 'rtl'>('auto');
  const [selectedEmoji, setSelectedEmoji] = useState<string | null>(null);
  const [showEmbedded, setShowEmbedded] = useState(false);
  const [embeddedRecentLimit, setEmbeddedRecentLimit] = useState<number | undefined>(undefined);
  const [clipOffscreen, setClipOffscreen] = useState(false);
  const [lifecycleLog, setLifecycleLog] = useState<string[]>([]);
  const log = (entry: string) => setLifecycleLog((prev) => [...prev.slice(-5), entry]);
  const describeResult = (result: { cancelled?: boolean; emoji?: string }) =>
    result.cancelled ? 'cancelled' : (result.emoji ?? '');

  const presentThenReplace = () => {
    EmojiSheetModule.present({ theme }).then((result) => log(`first: ${describeResult(result)}`));
    setTimeout(() => {
      EmojiSheetModule.dismiss();
      EmojiSheetModule.present({ theme }).then((result) => log(`second: ${describeResult(result)}`));
    }, 2000);
  };

  const presentThenAutoDismiss = () => {
    EmojiSheetModule.present({ theme }).then((result) => log(`auto: ${describeResult(result)}`));
    setTimeout(() => EmojiSheetModule.dismiss(), 4000);
  };

  const presentThenReload = () => {
    EmojiSheetModule.present({ theme });
    setTimeout(() => DevSettings.reload(), 2000);
  };
  const [themeSource, setThemeSource] = useState<'name' | 'object'>('object');
  const [appScheme, setAppScheme] = useState<'unspecified' | 'light' | 'dark'>('unspecified');
  const [largeGrid, setLargeGrid] = useState(false);
  const [frenchA11y, setFrenchA11y] = useState(false);
  const accessibility = frenchA11y ? frenchAccessibility : undefined;

  const effectiveDark = themeMode === 'system' ? systemScheme === 'dark' : themeMode === 'dark';
  const theme =
    themeMode === 'system'
      ? 'system'
      : themeSource === 'name'
        ? themeMode
        : effectiveDark
          ? darkTheme
          : lightTheme;

  const cycleAppScheme = () => {
    const next =
      appScheme === 'unspecified' ? 'light' : appScheme === 'light' ? 'dark' : 'unspecified';
    Appearance.setColorScheme(next);
    setAppScheme(next);
  };

  const handlePresentCustomColors = async () => {
    const result = await EmojiSheetModule.present({
      theme: {
        backgroundColor: 'black',
        searchBarBackgroundColor: '#333',
        textColor: 'white',
        textSecondaryColor: 'rgba(255, 255, 255, 0.6)',
        accentColor: 'orange',
        dividerColor: '#FFFFFF33',
        categoryBarBackgroundColor: 'navy',
        handleColor: 'orange',
      },
      layoutDirection,
    });

    if (!result.cancelled) {
      setSelectedEmoji(result.emoji);
    }
  };

  const appSchemeLabel =
    appScheme === 'unspecified' ? 'Unset' : appScheme === 'light' ? 'Light' : 'Dark';
  const bg = effectiveDark ? '#1A1A2E' : '#FFFFFF';
  const textColor = effectiveDark ? '#FFFFFF' : '#000000';

  const cycleTheme = () => {
    setThemeMode((prev) => {
      if (prev === 'light') return 'dark';
      if (prev === 'dark') return 'system';
      return 'light';
    });
  };

  const themeModeLabel = themeMode === 'system' ? 'System' : themeMode === 'dark' ? 'Dark' : 'Light';
  const layoutDirectionLabel =
    layoutDirection === 'auto' ? 'Auto' : layoutDirection === 'rtl' ? 'RTL' : 'LTR';

  const presentTopBar = async (direction: typeof layoutDirection) => {
    const result = await EmojiSheetModule.present({
      theme,
      layoutDirection: direction,
      translations: {
        searchPlaceholder: 'Find an emoji...',
        noResultsText: 'Nothing found',
        accessibility,
      },
      snapPoints: [0.5, 1.0],
      categoryBarPosition: 'top',
      excludeEmojis: ['thumbs_down'],
    });

    if (!result.cancelled) {
      setSelectedEmoji(result.emoji);
    }
  };

  const handlePresentUntypedCategoryNames = async () => {
    const untypedCategoryNames = { flags: 1, objects: 'Things' } as unknown as Record<
      string,
      string
    >;
    const result = await EmojiSheetModule.present({
      theme,
      layoutDirection,
      translations: { categoryNames: untypedCategoryNames },
    });

    if (!result.cancelled) {
      setSelectedEmoji(result.emoji);
    }
  };

  const presentWithSheetOptions = async (
    options: Pick<EmojiSheetPresentOptions, 'snapPoints' | 'gestureEnabled'>
  ) => {
    const result = await EmojiSheetModule.present({ theme, layoutDirection, ...options });

    if (!result.cancelled) {
      setSelectedEmoji(result.emoji);
    }
  };

  const cycleEmbeddedRecentLimit = () => {
    setEmbeddedRecentLimit((prev) => {
      if (prev === undefined) return -1;
      if (prev === -1) return -2;
      return undefined;
    });
  };

  const handlePresentBottomBar = async () => {
    const result = await EmojiSheetModule.present({
      theme,
      layoutDirection,
      categoryBarPosition: 'bottom',
      columns: 8,
      emojiSize: 28,
      excludeEmojis: ['pile_of_poo'],
    });

    if (!result.cancelled) {
      setSelectedEmoji(result.emoji);
    }
  };

  const handlePresentLargeEmoji = async () => {
    const result = await EmojiSheetModule.present({
      theme,
      layoutDirection,
      columns: 6,
      emojiSize: 48,
    });

    if (!result.cancelled) {
      setSelectedEmoji(result.emoji);
    }
  };

  return (
    <SafeAreaView style={[styles.container, { backgroundColor: bg }]}>
      <ScrollView
        contentContainerStyle={styles.scrollContent}
        showsVerticalScrollIndicator={false}
        removeClippedSubviews={clipOffscreen}
      >
        <Text style={[styles.title, { color: textColor }]}>expo-native-sheet-emojis</Text>

        {selectedEmoji && <Text style={styles.selectedEmoji}>{selectedEmoji}</Text>}

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#EA4578' }]}
          onPress={() => presentTopBar(layoutDirection)}
        >
          <Text style={styles.buttonText}>Present (Top Bar)</Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#7E80B6' }]}
          onPress={handlePresentBottomBar}
        >
          <Text style={styles.buttonText}>Present (Bottom Bar)</Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#009688' }]}
          onPress={() => presentTopBar('rtl')}
        >
          <Text style={styles.buttonText}>Present In RTL Layout</Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#5C6BC0' }]}
          onPress={handlePresentUntypedCategoryNames}
        >
          <Text style={styles.buttonText}>Present (Untyped Category Names)</Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#5C6BC0' }]}
          onPress={() => presentWithSheetOptions({ snapPoints: [0.25, 1.0] })}
        >
          <Text style={styles.buttonText}>Present Quarter Height</Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#5C6BC0' }]}
          onPress={() => presentWithSheetOptions({ gestureEnabled: false })}
        >
          <Text style={styles.buttonText}>Present Without Dismiss Gestures</Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#3C7BD4' }]}
          onPress={handlePresentLargeEmoji}
        >
          <Text style={styles.buttonText}>Present (Large Emoji)</Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: effectiveDark ? '#333' : '#DDD' }]}
          onPress={cycleTheme}
        >
          <Text style={[styles.buttonText, { color: textColor }]}>
            Theme: {themeModeLabel}
          </Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: effectiveDark ? '#333' : '#DDD' }]}
          onPress={() => setThemeSource(themeSource === 'name' ? 'object' : 'name')}
        >
          <Text style={[styles.buttonText, { color: textColor }]}>
            Theme Source: {themeSource === 'name' ? 'Name' : 'Object'}
          </Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: effectiveDark ? '#333' : '#DDD' }]}
          onPress={cycleAppScheme}
        >
          <Text style={[styles.buttonText, { color: textColor }]}>
            App Appearance: {appSchemeLabel}
          </Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#5B6C8F' }]}
          onPress={handlePresentCustomColors}
        >
          <Text style={styles.buttonText}>Present (Custom Colors)</Text>
        </TouchableOpacity>

        <View style={styles.controlGroup}>
          <Text style={[styles.controlLabel, { color: textColor }]}>
            Layout Direction: {layoutDirectionLabel}
          </Text>
          <View style={styles.directionRow}>
            {(['auto', 'ltr', 'rtl'] as const).map((direction) => {
              const isActive = layoutDirection === direction;
              const label =
                direction === 'auto' ? 'Auto' : direction === 'rtl' ? 'RTL' : 'LTR';

              return (
                <TouchableOpacity
                  key={direction}
                  style={[
                    styles.directionButton,
                    {
                      backgroundColor: isActive
                        ? '#EA4578'
                        : effectiveDark
                          ? '#333'
                          : '#E7E7E7',
                    },
                  ]}
                  onPress={() => setLayoutDirection(direction)}
                >
                  <Text
                    style={[
                      styles.directionButtonText,
                      { color: isActive ? '#FFFFFF' : textColor },
                    ]}
                  >
                    {label}
                  </Text>
                </TouchableOpacity>
              );
            })}
          </View>
        </View>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: effectiveDark ? '#333' : '#DDD' }]}
          onPress={() => setFrenchA11y(!frenchA11y)}
        >
          <Text style={[styles.buttonText, { color: textColor }]}>
            Screen Reader Strings: {frenchA11y ? 'French' : 'Default'}
          </Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#D4A03C' }]}
          onPress={() => EmojiSheetModule.clearRecents()}
        >
          <Text style={styles.buttonText}>Clear Recents</Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: '#D4A03C' }]}
          onPress={() => EmojiSheetModule.clearSkinTonePreferences()}
        >
          <Text style={styles.buttonText}>Clear Skin Tones</Text>
        </TouchableOpacity>

        <TouchableOpacity
          testID="present-then-replace"
          style={[styles.button, { backgroundColor: '#5C6BC0' }]}
          onPress={presentThenReplace}
        >
          <Text style={styles.buttonText}>Present, Re-present In 2s</Text>
        </TouchableOpacity>

        <TouchableOpacity
          testID="present-then-dismiss"
          style={[styles.button, { backgroundColor: '#5C6BC0' }]}
          onPress={presentThenAutoDismiss}
        >
          <Text style={styles.buttonText}>Present, Dismiss In 4s</Text>
        </TouchableOpacity>

        <TouchableOpacity
          testID="present-then-reload"
          style={[styles.button, { backgroundColor: '#5C6BC0' }]}
          onPress={presentThenReload}
        >
          <Text style={styles.buttonText}>Present, Reload JS In 2s</Text>
        </TouchableOpacity>

        <TextInput
          testID="present-over-keyboard"
          style={[styles.input, { color: textColor, borderColor: textColor }]}
          placeholder="Focus to present over the keyboard"
          placeholderTextColor="#888"
          onFocus={() => setTimeout(() => presentTopBar(layoutDirection), 800)}
        />

        <TouchableOpacity
          testID="toggle-clip-offscreen"
          style={[styles.button, { backgroundColor: effectiveDark ? '#333' : '#DDD' }]}
          onPress={() => setClipOffscreen(!clipOffscreen)}
        >
          <Text style={[styles.buttonText, { color: textColor }]}>
            Clip Offscreen Views: {clipOffscreen ? 'On' : 'Off'}
          </Text>
        </TouchableOpacity>

        <Text testID="lifecycle-log" style={[styles.log, { color: textColor }]}>
          {lifecycleLog.join('\n') || 'Lifecycle log'}
        </Text>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: effectiveDark ? '#333' : '#DDD' }]}
          onPress={() => setShowEmbedded(!showEmbedded)}
        >
          <Text style={[styles.buttonText, { color: textColor }]}>
            {showEmbedded ? 'Hide' : 'Show'} Embedded View
          </Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: effectiveDark ? '#333' : '#DDD' }]}
          onPress={cycleEmbeddedRecentLimit}
        >
          <Text style={[styles.buttonText, { color: textColor }]}>
            Embedded Recent Limit: {embeddedRecentLimit ?? 'Default'}
          </Text>
        </TouchableOpacity>

        <TouchableOpacity
          style={[styles.button, { backgroundColor: effectiveDark ? '#333' : '#DDD' }]}
          onPress={() => setLargeGrid(!largeGrid)}
        >
          <Text style={[styles.buttonText, { color: textColor }]}>
            Embedded Grid: {largeGrid ? 'Large' : 'Default'}
          </Text>
        </TouchableOpacity>

        {showEmbedded && (
          <View style={styles.embeddedContainer}>
            <EmojiSheetView
              style={styles.embeddedView}
              theme={theme}
              layoutDirection={layoutDirection}
              emojiSize={largeGrid ? 48 : 32}
              recentLimit={embeddedRecentLimit ?? (largeGrid ? 5 : undefined)}
              excludeEmojis={largeGrid ? ['keycap', 'grinning_face'] : ['keycap']}
              translations={{
                categoryNames: largeGrid ? { smileys_emotion: 'Smiles' } : undefined,
                accessibility,
              }}
              onEmojiSelected={(emoji) => setSelectedEmoji(emoji)}
              onOpen={() => log('embedded: open')}
              onDismiss={() => log('embedded: dismiss')}
            />
          </View>
        )}
      </ScrollView>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  scrollContent: {
    alignItems: 'center',
    paddingTop: 60,
    paddingBottom: 24,
  },
  title: {
    fontSize: 20,
    fontWeight: '700',
    marginBottom: 20,
  },
  selectedEmoji: {
    fontSize: 64,
    marginBottom: 20,
  },
  button: {
    paddingHorizontal: 24,
    paddingVertical: 14,
    borderRadius: 12,
    marginBottom: 12,
    minWidth: 240,
    alignItems: 'center',
  },
  buttonText: {
    color: '#FFFFFF',
    fontSize: 16,
    fontWeight: '600',
  },
  controlGroup: {
    width: '100%',
    alignItems: 'center',
    marginBottom: 12,
  },
  controlLabel: {
    fontSize: 16,
    fontWeight: '600',
    marginBottom: 10,
  },
  directionRow: {
    flexDirection: 'row',
    gap: 8,
  },
  directionButton: {
    minWidth: 72,
    paddingHorizontal: 16,
    paddingVertical: 12,
    borderRadius: 12,
    alignItems: 'center',
  },
  directionButtonText: {
    fontSize: 15,
    fontWeight: '600',
  },
  input: {
    minWidth: 240,
    borderWidth: 1,
    borderRadius: 12,
    paddingHorizontal: 16,
    paddingVertical: 12,
    marginBottom: 12,
  },
  log: {
    fontSize: 13,
    marginBottom: 12,
    textAlign: 'center',
  },
  embeddedContainer: {
    height: 520,
    width: '100%',
    marginTop: 16,
  },
  embeddedView: {
    flex: 1,
  },
});
