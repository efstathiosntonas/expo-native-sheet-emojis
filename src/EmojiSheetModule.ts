import { NativeModule, requireNativeModule } from 'expo';
import type { EmojiSheetResult, EmojiSheetPresentOptions } from './EmojiSheetModule.types';
import { nativeTheme, nativeTranslations } from './nativeOptions';

type NativeOptions = Record<string, unknown>;

function flattenOptions(options: EmojiSheetPresentOptions): NativeOptions {
  const flat: NativeOptions = {
    ...nativeTheme(options.theme),
    ...nativeTranslations(options.translations),
  };

  // Layout & behavior
  if (options.layoutDirection) flat.layoutDirection = options.layoutDirection;
  if (options.snapPoints) flat.snapPoints = options.snapPoints;
  if (options.categoryBarPosition) flat.categoryBarPosition = options.categoryBarPosition;
  if (options.columns != null) flat.columns = options.columns;
  if (options.emojiSize != null) flat.emojiSize = options.emojiSize;
  if (options.recentLimit != null) flat.recentLimit = options.recentLimit;
  if (options.showSearch != null) flat.showSearch = options.showSearch;
  if (options.showRecents != null) flat.showRecents = options.showRecents;
  if (options.enableSkinTones != null) flat.enableSkinTones = options.enableSkinTones;
  if (options.enableHaptics != null) flat.enableHaptics = options.enableHaptics;
  if (options.enableAnimations != null) flat.enableAnimations = options.enableAnimations;
  if (options.gestureEnabled != null) flat.gestureEnabled = options.gestureEnabled;
  if (options.backdropOpacity != null) flat.backdropOpacity = options.backdropOpacity;
  if (options.excludeEmojis) flat.excludeEmojis = options.excludeEmojis;

  return flat;
}

type SheetOpenedEvent = { presentationId?: string };

declare class EmojiSheetModuleType extends NativeModule<{
  onSheetOpened: (event: SheetOpenedEvent) => void;
}> {
  present(options: NativeOptions): Promise<EmojiSheetResult>;
  dismiss(): Promise<void>;
  clearRecents(): Promise<void>;
  clearSkinTonePreferences(): Promise<void>;
}

const NativeEmojiSheet = requireNativeModule<EmojiSheetModuleType>('EmojiSheet');

let nextPresentationId = 0;
// Older builds send an empty event. Its owner is the oldest pending request,
// including requests without an onOpen listener.
const pendingPresentationIds = new Set<string>();

export type { EmojiSheetResult };

export default {
  async present(options: EmojiSheetPresentOptions = {}): Promise<EmojiSheetResult> {
    const { onOpen } = options;
    const presentationId = String(++nextPresentationId);
    const nativeOptions = flattenOptions(options);
    nativeOptions.presentationId = presentationId;
    pendingPresentationIds.add(presentationId);
    let subscription: ReturnType<typeof NativeEmojiSheet.addListener> | null = null;

    try {
      if (onOpen) {
        subscription = NativeEmojiSheet.addListener('onSheetOpened', (event) => {
          const owner = event?.presentationId ?? pendingPresentationIds.values().next().value;
          if (!subscription || owner !== presentationId) return;
          subscription.remove();
          subscription = null;
          onOpen.call(options);
        });
      }

      return await NativeEmojiSheet.present(nativeOptions);
    } finally {
      pendingPresentationIds.delete(presentationId);
      subscription?.remove();
      subscription = null;
    }
  },
  dismiss(): Promise<void> {
    return NativeEmojiSheet.dismiss();
  },
  clearRecents(): Promise<void> {
    return NativeEmojiSheet.clearRecents();
  },
  clearSkinTonePreferences(): Promise<void> {
    return NativeEmojiSheet.clearSkinTonePreferences();
  },
};
