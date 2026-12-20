import { type NativeModule, requireNativeModule, requireNativeView } from 'expo';
import * as React from 'react';
import type { EmojiSheetNativeViewProps, EmojiSheetViewProps } from './EmojiSheetModule.types';
import { nativeAccessibilityStrings, nativeTheme, nativeTranslations } from './nativeOptions';

const NativeView: React.ComponentType<EmojiSheetNativeViewProps> = requireNativeView('EmojiSheet');

type ViewEvent = { nativeEvent: { attachmentId?: string } };
declare class ViewEvents extends NativeModule<{
  onEmojiSheetViewDismissed: (event: { attachmentId: string }) => void;
}> {}
const viewEvents = requireNativeModule<ViewEvents>('EmojiSheet');
type Attachment = {
  id?: string;
  subscription?: ReturnType<ViewEvents['addListener']>;
};

export default function EmojiSheetView({
  onEmojiSelected,
  onDismiss,
  onOpen,
  theme,
  translations,
  layoutDirection,
  categoryBarPosition,
  columns,
  emojiSize,
  recentLimit,
  showSearch,
  showRecents,
  enableSkinTones,
  enableHaptics,
  enableAnimations,
  excludeEmojis,
  ...rest
}: EmojiSheetViewProps) {
  const attachment = React.useRef<Attachment | null>(null);
  const latestDismiss = React.useRef(onDismiss);
  const mounted = React.useRef(false);
  const accessibility = translations?.accessibility;
  const accessibilityStrings = React.useMemo(
    () => nativeAccessibilityStrings(accessibility),
    [accessibility]
  );

  React.useInsertionEffect(() => {
    latestDismiss.current = onDismiss;
  }, [onDismiss]);

  const notifyDismiss = React.useCallback((id?: string) => {
    const current = attachment.current;
    if (!current || current.id !== id) return;
    attachment.current = null;
    current.subscription?.remove();
    const dismiss = latestDismiss.current;
    dismiss?.();
  }, []);

  React.useInsertionEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
      const current = attachment.current;
      if (current) queueMicrotask(() => notifyDismiss(current.id));
    };
  }, [notifyDismiss]);

  return (
    <NativeView
      {...rest}
      {...nativeTheme(theme)}
      {...nativeTranslations(translations, accessibilityStrings)}
      layoutDirection={layoutDirection}
      categoryBarPosition={categoryBarPosition}
      columns={columns}
      emojiSize={emojiSize}
      recentLimit={recentLimit}
      showSearch={showSearch}
      showRecents={showRecents}
      enableSkinTones={enableSkinTones}
      enableHaptics={enableHaptics}
      enableAnimations={enableAnimations}
      excludeEmojis={excludeEmojis}
      onEmojiSelected={({ nativeEvent }) => {
        onEmojiSelected(nativeEvent.emoji, nativeEvent.name, nativeEvent.id);
      }}
      onDismiss={(event: ViewEvent) => notifyDismiss(event?.nativeEvent?.attachmentId)}
      onOpen={(event: ViewEvent) => {
        if (!mounted.current) return;
        const id = event?.nativeEvent?.attachmentId;
        const previous = attachment.current;
        if (previous) {
          if (previous.id === id) return;
          notifyDismiss(previous.id);
        }
        const subscription = id
          ? viewEvents.addListener('onEmojiSheetViewDismissed', ({ attachmentId }) =>
              notifyDismiss(attachmentId)
            )
          : undefined;
        attachment.current = { id, subscription };
        onOpen?.();
      }}
    />
  );
}
