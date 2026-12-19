import { requireNativeView } from 'expo';
import * as React from 'react';
import type { EmojiSheetNativeViewProps, EmojiSheetViewProps } from './EmojiSheetModule.types';

const NativeView: React.ComponentType<EmojiSheetNativeViewProps> = requireNativeView('EmojiSheet');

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
  const dismissed = React.useRef(false);
  const latestDismiss = React.useRef(onDismiss);
  const mounted = React.useRef(false);

  React.useLayoutEffect(() => {
    latestDismiss.current = onDismiss;
  }, [onDismiss]);

  const notifyDismiss = React.useCallback(() => {
    if (dismissed.current) return;
    dismissed.current = true;
    latestDismiss.current?.();
  }, []);

  React.useLayoutEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
      // Fabric can remove the native event target before the deferred detach
      // event arrives. Ignore a synchronous Strict Mode remount.
      queueMicrotask(() => {
        if (!mounted.current) notifyDismiss();
      });
    };
  }, [notifyDismiss]);

  return (
    <NativeView
      {...rest}
      theme={typeof theme === 'string' ? theme : undefined}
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
      searchPlaceholder={translations?.searchPlaceholder}
      noResultsText={translations?.noResultsText}
      categoryNames={translations?.categoryNames}
      onEmojiSelected={({ nativeEvent }) => {
        onEmojiSelected(nativeEvent.emoji, nativeEvent.name, nativeEvent.id);
      }}
      onDismiss={notifyDismiss}
      onOpen={() => {
        dismissed.current = false;
        onOpen?.();
      }}
    />
  );
}
