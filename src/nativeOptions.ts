import { processColor } from 'react-native';
import type { EmojiSheetTheme, EmojiSheetTranslations } from './EmojiSheetModule.types';

export type NativeCustomTheme = Record<string, string | number>;

export type NativeTheme = {
  theme?: string;
  customTheme?: NativeCustomTheme;
};

export type NativeTranslations = {
  searchPlaceholder?: string;
  noResultsText?: string;
  categoryNames?: EmojiSheetTranslations['categoryNames'];
};

export function nativeColor(value: unknown): string | undefined {
  if (typeof value !== 'string') return undefined;
  const processed = processColor(value);
  if (typeof processed !== 'number') return undefined;
  const argb = processed >>> 0;
  const rgba = ((argb << 8) | (argb >>> 24)) >>> 0;
  return `#${rgba.toString(16).padStart(8, '0').toUpperCase()}`;
}

export function nativeTheme(theme: EmojiSheetTheme | string | undefined): NativeTheme {
  if (!theme) return {};
  if (typeof theme === 'string') return { theme };
  const customTheme: NativeCustomTheme = {};
  for (const [key, value] of Object.entries(theme)) {
    if (key === 'backdropOpacity') {
      if (typeof value === 'number' && Number.isFinite(value)) customTheme[key] = value;
      continue;
    }
    const color = nativeColor(value);
    if (color) customTheme[key] = color;
  }
  return { theme: 'custom', customTheme };
}

export function nativeTranslations(
  translations: EmojiSheetTranslations | undefined
): NativeTranslations {
  const native: NativeTranslations = {};
  if (!translations) return native;
  if (translations.searchPlaceholder != null)
    native.searchPlaceholder = translations.searchPlaceholder;
  if (translations.noResultsText != null) native.noResultsText = translations.noResultsText;
  if (translations.categoryNames) native.categoryNames = translations.categoryNames;
  return native;
}
