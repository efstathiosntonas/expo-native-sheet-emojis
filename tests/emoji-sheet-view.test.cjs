'use strict';

const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');
const { readFileSync } = require('node:fs');
const { test } = require('node:test');
const { compileFunction } = require('node:vm');
const React = require('react');
const { create } = require('react-test-renderer');
const ts = require('typescript');

globalThis.IS_REACT_ACT_ENVIRONMENT = true;

// Use real React commits and control only the events dispatched by the Expo host view.
const filename = require.resolve('../src/EmojiSheetView.tsx');
const { outputText } = ts.transpileModule(readFileSync(filename, 'utf8'), {
  compilerOptions: {
    module: ts.ModuleKind.CommonJS,
    target: ts.ScriptTarget.ES2022,
    jsx: ts.JsxEmit.ReactJSX,
  },
});
const viewExports = {};
const events = new EventEmitter();
const expo = {
  requireNativeView: () => 'EmojiSheet',
  requireNativeModule: () => ({
    addListener(event, listener) {
      events.on(event, listener);
      return { remove: () => events.off(event, listener) };
    },
  }),
};
compileFunction(outputText, ['exports', 'require'], { filename })(viewExports, (name) =>
  name === 'expo' ? expo : require(name)
);

async function mount(props, initialMode = 'visible') {
  const tree = (mode, props) =>
    React.createElement(
      React.StrictMode,
      null,
      React.createElement(
        React.Activity,
        { mode },
        React.createElement(viewExports.default, { onEmojiSelected() {}, ...props })
      )
    );
  let renderer;
  await React.act(() => {
    renderer = create(tree(initialMode, props));
  });
  return {
    native: () => renderer.root.findByType('EmojiSheet').props,
    update: (mode, nextProps = props) => React.act(() => renderer.update(tree(mode, nextProps))),
    unmount: () => React.act(() => renderer.unmount()),
  };
}

test('hiding and revealing a still-attached view preserves its open lifetime', async () => {
  const calls = [];
  const view = await mount({ onDismiss: () => calls.push('initial') });
  view.native().onOpen();
  await view.update('hidden');
  await Promise.resolve();
  assert.deepEqual(calls, []);
  await view.update('visible', { onDismiss: () => calls.push('latest') });
  await view.unmount();
  assert.deepEqual(calls, ['latest']);
});

test('deleting a hidden view uses the most recent committed handler', async () => {
  const calls = [];
  const view = await mount({ onDismiss: () => calls.push('initial') });
  const native = view.native();
  const attachment = { attachmentId: 'hidden' };
  native.onOpen({ nativeEvent: attachment });
  await view.update('hidden', {
    onDismiss() {
      assert.equal(this, undefined);
      calls.push('hidden');
    },
  });
  assert.deepEqual(calls, []);
  await view.unmount();
  // React skips insertion cleanup when deleting an already hidden Activity.
  // Native detach can still reach the module after Fabric drops its view target.
  events.emit('onEmojiSheetViewDismissed', attachment);
  assert.deepEqual(calls, ['hidden']);
  native.onDismiss({ nativeEvent: attachment });
  assert.deepEqual(calls, ['hidden']);
  assert.equal(events.listenerCount('onEmojiSheetViewDismissed'), 0);
});

test('a late native detach cannot dismiss a new attachment or another picker', async () => {
  const calls = [];
  const first = await mount({ onDismiss: () => calls.push('first') });
  const second = await mount({ onDismiss: () => calls.push('second') });
  const original = { nativeEvent: { attachmentId: 'original' } };
  first.native().onOpen(original);
  second.native().onOpen({ nativeEvent: { attachmentId: 'second' } });
  first.native().onDismiss(original);
  first.native().onOpen({ nativeEvent: { attachmentId: 'reopened' } });
  events.emit('onEmojiSheetViewDismissed', original.nativeEvent);
  first.native().onDismiss(original);
  assert.deepEqual(calls, ['first']);
  events.emit('onEmojiSheetViewDismissed', { attachmentId: 'second' });
  assert.deepEqual(calls, ['first', 'second']);
  await first.unmount();
  await second.unmount();
  assert.deepEqual(calls, ['first', 'second', 'first']);
  assert.equal(events.listenerCount('onEmojiSheetViewDismissed'), 0);
});

test('a view removed before native attachment never dismisses', async () => {
  for (const mode of ['visible', 'hidden']) {
    const calls = [];
    const view = await mount({ onDismiss: () => calls.push('dismiss') }, mode);
    assert.equal(events.listenerCount('onEmojiSheetViewDismissed'), 0);
    await view.unmount();
    assert.deepEqual(calls, []);
  }
});

test('duplicate opens share one listener and a throwing handler cannot retain it', async () => {
  const calls = [];
  const view = await mount({
    onOpen: () => calls.push('open'),
    onDismiss() {
      assert.equal(events.listenerCount('onEmojiSheetViewDismissed'), 0);
      throw new Error('dismiss failed');
    },
  });
  const native = view.native();
  const attachment = { nativeEvent: { attachmentId: 'throwing' } };
  native.onOpen(attachment);
  native.onOpen(attachment);
  assert.deepEqual(calls, ['open']);
  assert.equal(events.listenerCount('onEmojiSheetViewDismissed'), 1);
  assert.throws(() => native.onDismiss(attachment), /dismiss failed/);
  events.emit('onEmojiSheetViewDismissed', attachment.nativeEvent);
  await view.unmount();
});

test('native dismissal and deletion share one notification per opening', async () => {
  const calls = [];
  const view = await mount({
    onOpen: () => calls.push('open'),
    onDismiss() {
      assert.equal(this, undefined);
      calls.push('dismiss');
    },
  });
  const native = view.native();
  native.onOpen();
  native.onDismiss();
  native.onDismiss();
  native.onOpen();
  await view.unmount();
  assert.deepEqual(calls, ['open', 'dismiss', 'open', 'dismiss']);
  native.onDismiss();
  native.onOpen();
  native.onDismiss();
  assert.deepEqual(calls, ['open', 'dismiss', 'open', 'dismiss']);
});

test('a mounted view that leaves the window dismisses and reopens when it returns', async () => {
  const calls = [];
  const view = await mount({
    onOpen: () => calls.push('open'),
    onDismiss: () => calls.push('dismiss'),
  });
  const native = view.native();
  native.onOpen({ nativeEvent: { attachmentId: 'tab-a' } });
  events.emit('onEmojiSheetViewDismissed', { attachmentId: 'tab-a' });
  native.onDismiss({ nativeEvent: { attachmentId: 'tab-a' } });
  assert.deepEqual(calls, ['open', 'dismiss']);
  native.onOpen({ nativeEvent: { attachmentId: 'tab-b' } });
  assert.deepEqual(calls, ['open', 'dismiss', 'open']);
  await view.unmount();
  await Promise.resolve();
  assert.deepEqual(calls, ['open', 'dismiss', 'open', 'dismiss']);
  assert.equal(events.listenerCount('onEmojiSheetViewDismissed'), 0);
});
