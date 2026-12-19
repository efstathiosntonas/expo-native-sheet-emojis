import { type ViewProps } from 'react-native';

export type EmojiSheetTheme = {
  backgroundColor: string;
  searchBarBackgroundColor: string;
  textColor: string;
  textSecondaryColor: string;
  searchTextColor?: string;
  placeholderTextColor?: string;
  accentColor: string;
  selectionColor?: string;
  categoryIconColor?: string;
  categoryActiveIconColor?: string;
  categoryActiveBackgroundColor?: string;
  handleColor?: string;
  dividerColor: string;
  categoryBarBackgroundColor?: string;
  backdropOpacity?: number;
};

export type EmojiCategory =
  | 'frequently_used'
  | 'smileys_emotion'
  | 'people_body'
  | 'animals_nature'
  | 'food_drink'
  | 'travel_places'
  | 'activities'
  | 'objects'
  | 'symbols'
  | 'flags'
  | 'search_results';

export type EmojiSheetAccessibilityTranslations = {
  dismissSheet?: string;
  dismissSheetHint?: string;
  skinToneHint?: string;
  clearSearch?: string;
  skinToneDefault?: string;
  skinToneLight?: string;
  skinToneMediumLight?: string;
  skinToneMedium?: string;
  skinToneMediumDark?: string;
  skinToneDark?: string;
};

export type EmojiSheetTranslations = {
  searchPlaceholder?: string;
  noResultsText?: string;
  categoryNames?: Partial<Record<EmojiCategory, string>>;
  accessibility?: EmojiSheetAccessibilityTranslations;
};

export type EmojiSheetPresentOptions = {
  theme?: EmojiSheetTheme | 'dark' | 'light' | 'system';
  translations?: EmojiSheetTranslations;
  layoutDirection?: 'ltr' | 'rtl' | 'auto';
  snapPoints?: [number, number];
  categoryBarPosition?: 'top' | 'bottom';
  /** Integer from 1 to 100. Defaults to 7. */
  columns?: number;
  /** Positive, finite emoji font size. Defaults to 32. */
  emojiSize?: number;
  /** Maximum recent emojis shown. Defaults to 30. Negative integers count as zero. */
  recentLimit?: number;
  showSearch?: boolean;
  showRecents?: boolean;
  enableSkinTones?: boolean;
  enableHaptics?: boolean;
  enableAnimations?: boolean;
  gestureEnabled?: boolean;
  backdropOpacity?: number;
  /** For compatibility, 'keycap' hides both # and *. 'keycap_asterisk' hides only *. */
  excludeEmojis?: string[];
  onOpen?: () => void;
};

export type EmojiSheetResult =
  | { emoji: string; name: string; id: string; cancelled?: never }
  | { cancelled: true; emoji?: never; name?: never; id?: never };

export type EmojiSelectionListener = (event: {
  nativeEvent: { emoji: string; name: string; id: string };
}) => void;

export type EmojiSheetViewProps = ViewProps & {
  onEmojiSelected: (emoji: string, name: string, id: string) => void;
  onDismiss?: () => void;
  onOpen?: () => void;
  theme?: EmojiSheetTheme | 'dark' | 'light' | 'system';
  translations?: EmojiSheetTranslations;
  layoutDirection?: 'ltr' | 'rtl' | 'auto';
  categoryBarPosition?: 'top' | 'bottom';
  /** Integer from 1 to 100. Defaults to 7. */
  columns?: number;
  /** Positive, finite emoji font size. Defaults to 32. */
  emojiSize?: number;
  /** Maximum recent emojis shown. Defaults to 30. Negative integers count as zero. */
  recentLimit?: number;
  showSearch?: boolean;
  showRecents?: boolean;
  enableSkinTones?: boolean;
  enableHaptics?: boolean;
  enableAnimations?: boolean;
  /** For compatibility, 'keycap' hides both # and *. 'keycap_asterisk' hides only *. */
  excludeEmojis?: string[];
};

export type EmojiSheetNativeViewProps = ViewProps & {
  onEmojiSelected: EmojiSelectionListener;
  onDismiss?: (event: { nativeEvent: {} }) => void;
  onOpen?: (event: { nativeEvent: {} }) => void;
  theme?: string;
  customTheme?: Record<string, string | number>;
  layoutDirection?: 'ltr' | 'rtl' | 'auto';
  categoryBarPosition?: string;
  /** Integer from 1 to 100. Defaults to 7. */
  columns?: number;
  /** Positive, finite emoji font size. Defaults to 32. */
  emojiSize?: number;
  /** Maximum recent emojis shown. Defaults to 30. Negative integers count as zero. */
  recentLimit?: number;
  showSearch?: boolean;
  showRecents?: boolean;
  enableSkinTones?: boolean;
  enableHaptics?: boolean;
  enableAnimations?: boolean;
  searchPlaceholder?: string;
  noResultsText?: string;
  categoryNames?: Partial<Record<EmojiCategory, string>>;
  accessibilityStrings?: EmojiSheetAccessibilityTranslations;
  excludeEmojis?: string[];
};
