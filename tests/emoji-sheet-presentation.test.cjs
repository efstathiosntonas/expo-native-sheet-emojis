'use strict';

const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');
const { readFileSync } = require('node:fs');
const { test } = require('node:test');
const { compileFunction } = require('node:vm');
const ts = require('typescript');

// Load the real wrapper with a controllable Expo bridge and no React Native runtime.
const filename = require.resolve('../src/EmojiSheetModule.ts');
const { outputText } = ts.transpileModule(readFileSync(filename, 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
});
const loadWrapper = compileFunction(outputText, ['exports', 'require'], { filename });

function setup() {
  const events = new EventEmitter();
  const calls = [];
  const native = {
    addListener(event, listener) {
      events.on(event, listener);
      return { remove: () => events.off(event, listener) };
    },
    present({ presentationId }) {
      return new Promise((resolve, reject) => {
        calls.push({ presentationId, resolve, reject });
      });
    },
  };
  const exports = {};
  loadWrapper(exports, () => ({ requireNativeModule: () => native }));
  const open = ({ presentationId }) => events.emit('onSheetOpened', { presentationId });
  return { sheet: exports.default, events, calls, native, open };
}

test('empty translations override the native defaults', async () => {
  const { sheet, native } = setup();
  native.present = async (options) => {
    assert.equal(options.searchPlaceholder, '');
    assert.equal(options.noResultsText, '');
    return { cancelled: true };
  };
  await sheet.present({ translations: { searchPlaceholder: '', noResultsText: '' } });
});

test('overlapping requests and late open events only notify the owning presentation', async () => {
  const { sheet, calls, events, open } = setup();
  const opened = [];
  const first = sheet.present({ onOpen: () => opened.push('first') });
  const overlap = sheet.present({ onOpen: () => opened.push('overlap') });

  open(calls[0]);
  open(calls[0]);
  assert.deepEqual(opened, ['first']);
  calls[1].resolve({ cancelled: true });
  assert.deepEqual(await overlap, { cancelled: true });
  const selection = { emoji: '👍', name: 'Thumbs up', id: 'thumbsup' };
  calls[0].resolve(selection);
  assert.deepEqual(await first, selection);

  const next = sheet.present({ onOpen: () => opened.push('next') });
  open(calls[0]);
  assert.deepEqual(opened, ['first']);
  open(calls[2]);
  assert.deepEqual(opened, ['first', 'next']);
  calls[2].resolve({ cancelled: true });
  await next;
  assert.equal(events.listenerCount('onSheetOpened'), 0);
});

test('the original handler is removed before it runs, even if it throws', async () => {
  const { sheet, calls, events, open } = setup();
  const options = {
    onOpen() {
      assert.equal(events.listenerCount('onSheetOpened'), 0);
      throw new Error('original handler');
    },
  };
  const result = sheet.present(options);
  delete options.onOpen;
  assert.throws(() => open(calls[0]), /original handler/);
  open(calls[0]);
  calls[0].resolve({ cancelled: true });
  await result;
});

test('a replaced onOpen method still receives the original options object', async () => {
  const { sheet, calls, open } = setup();
  const themes = [];
  const options = {
    theme: 'dark',
    onOpen() {
      assert.equal(this, options);
      themes.push(this.theme);
    },
  };
  const result = sheet.present(options);
  options.onOpen = () => assert.fail('replacement handler ran');
  open(calls[0]);
  assert.deepEqual(themes, ['dark']);
  calls[0].resolve({ cancelled: true });
  await result;
});

test('a legacy empty open event cannot leak to an overlapping request', async () => {
  const { sheet, calls, events } = setup();
  const first = sheet.present();
  const second = sheet.present({ onOpen: () => assert.fail('second request never opened') });
  events.emit('onSheetOpened', {});
  calls[1].resolve({ cancelled: true });
  calls[0].resolve({ cancelled: true });
  await Promise.all([first, second]);

  let opened = 0;
  const next = sheet.present({ onOpen: () => opened++ });
  events.emit('onSheetOpened', {});
  assert.equal(opened, 1);
  calls[2].resolve({ cancelled: true });
  await next;
});

test('a legacy open is handed off to a request started before the first finally runs', async () => {
  const { sheet, calls, events } = setup();
  const opened = [];
  const first = sheet.present();
  calls[0].resolve({ cancelled: true });
  const next = sheet.present({ onOpen: () => opened.push('next') });
  const last = sheet.present({ onOpen: () => opened.push('last') });
  await first;
  events.emit('onSheetOpened', {});
  events.emit('onSheetOpened');
  assert.deepEqual(opened, ['next']);
  calls[1].resolve({ cancelled: true });
  calls[2].resolve({ cancelled: true });
  await Promise.all([next, last]);
  assert.equal(events.listenerCount('onSheetOpened'), 0);
});

test('rejected overlaps release their place without stealing legacy open events', async () => {
  const { sheet, calls, events } = setup();
  const opened = [];
  const first = sheet.present({ onOpen: () => opened.push('first') });
  const rejected = sheet.present({ onOpen: () => assert.fail('rejected request opened') });
  calls[1].reject(new Error('busy'));
  await assert.rejects(rejected, /busy/);
  const next = sheet.present({ onOpen: () => opened.push('next') });
  events.emit('onSheetOpened', {});
  assert.deepEqual(opened, ['first']);
  calls[0].reject(new Error('lost activity'));
  await assert.rejects(first, /lost activity/);
  events.emit('onSheetOpened', {});
  assert.deepEqual(opened, ['first', 'next']);
  calls[2].resolve({ cancelled: true });
  await next;
  assert.equal(events.listenerCount('onSheetOpened'), 0);
});

test('native failures remove pending handlers and release ownership', async () => {
  const { sheet, calls, events, native } = setup();
  const onOpen = () => assert.fail('failed request opened');
  const pending = sheet.present({ onOpen });
  calls[0].reject(new Error('rejected'));
  await assert.rejects(pending, /rejected/);
  assert.equal(events.listenerCount('onSheetOpened'), 0);

  const present = native.present;
  native.present = () => {
    throw new Error('synchronous');
  };
  await assert.rejects(sheet.present({ onOpen }), /synchronous/);
  assert.equal(events.listenerCount('onSheetOpened'), 0);

  native.present = present;
  let opened = 0;
  const next = sheet.present({ onOpen: () => opened++ });
  events.emit('onSheetOpened', {});
  assert.equal(opened, 1);
  calls[1].resolve({ cancelled: true });
  await next;
});
