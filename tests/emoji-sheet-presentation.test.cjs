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
const normalizeColor = require('@react-native/normalize-colors');

function processColor(color) {
  const normalized = normalizeColor(color);
  if (typeof normalized !== 'number') return undefined;
  return ((normalized << 24) | (normalized >>> 8)) >>> 0;
}

function loadSource(path, modules) {
  const sourceFile = require.resolve(path);
  const { outputText: source } = ts.transpileModule(readFileSync(sourceFile, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
  });
  const moduleExports = {};
  compileFunction(source, ['exports', 'require'], { filename: sourceFile })(
    moduleExports,
    (name) => {
      assert.ok(name in modules, `unexpected import ${name}`);
      return modules[name];
    }
  );
  return moduleExports;
}

const nativeOptions = loadSource('../src/nativeOptions.ts', { 'react-native': { processColor } });
const themes = loadSource('../src/themes.ts', {});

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
  const expo = { requireNativeModule: () => native };
  loadWrapper(exports, (name) => (name === './nativeOptions' ? nativeOptions : expo));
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

test('screen reader translations reach native as string-only accessibility strings', async () => {
  const { sheet, native } = setup();
  const received = [];
  native.present = async (options) => {
    received.push(options);
    return { cancelled: true };
  };
  await sheet.present({
    translations: {
      accessibility: {
        dismissSheet: 'Fermer le sélecteur',
        dismissSheetHint: '',
        skinToneHint: 'Maintenir pour choisir le teint',
        clearSearch: undefined,
        skinToneDark: 'Teint foncé',
      },
    },
  });
  await sheet.present({ translations: { searchPlaceholder: 'Rechercher' } });
  assert.deepEqual(received[0].accessibilityStrings, {
    dismissSheet: 'Fermer le sélecteur',
    dismissSheetHint: '',
    skinToneHint: 'Maintenir pour choisir le teint',
    skinToneDark: 'Teint foncé',
  });
  assert.equal('accessibility' in received[0], false);
  assert.equal('accessibilityStrings' in received[1], false);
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

const nativePalettes = {
  light: {
    backgroundColor: '#FFFFFFFF',
    searchBarBackgroundColor: '#F0F0F0FF',
    textColor: '#000000FF',
    textSecondaryColor: '#00000080',
    accentColor: '#EA4578FF',
    dividerColor: '#E0E0E0FF',
    categoryIconColor: '#00000080',
    categoryActiveIconColor: '#EA4578FF',
    categoryActiveBackgroundColor: '#E0E0E0FF',
    handleColor: '#B8B8B8FF',
    categoryBarBackgroundColor: '#FFFFFFFF',
    backdropOpacity: 0.22,
  },
  dark: {
    backgroundColor: '#1A1A2EFF',
    searchBarBackgroundColor: '#2A2F39FF',
    textColor: '#FFFFFFFF',
    textSecondaryColor: '#FFFFFF99',
    accentColor: '#EA4578FF',
    dividerColor: '#FFFFFF26',
    categoryIconColor: '#FFFFFF80',
    categoryActiveIconColor: '#EA4578FF',
    categoryActiveBackgroundColor: '#FFFFFF26',
    handleColor: '#808080FF',
    categoryBarBackgroundColor: '#1A1A2EFF',
    backdropOpacity: 0.4,
  },
};

async function presentedOptions(options) {
  const { sheet, native } = setup();
  let received;
  native.present = async (nativeOptions) => {
    received = nativeOptions;
    return { cancelled: true };
  };
  await sheet.present(options);
  return received;
}

test('named themes reach native unchanged', async () => {
  for (const theme of ['light', 'dark', 'system']) {
    const options = await presentedOptions({ theme });
    assert.equal(options.theme, theme);
    assert.equal(options.customTheme, undefined);
  }
});

test('exported presets resolve to the native light and dark palettes', async () => {
  for (const [name, preset] of [
    ['light', themes.lightTheme],
    ['dark', themes.darkTheme],
  ]) {
    const options = await presentedOptions({ theme: preset });
    assert.equal(options.theme, 'custom');
    assert.deepEqual(options.customTheme, nativePalettes[name]);
  }
});

test('custom theme colours are normalized to #RRGGBBAA on both platforms', async () => {
  const options = await presentedOptions({
    theme: {
      backgroundColor: 'black',
      searchBarBackgroundColor: '#abc',
      textColor: 'rgba(255, 0, 0, 0.5)',
      textSecondaryColor: '#1234567',
      accentColor: '#ea457880',
      dividerColor: 'not a colour',
      handleColor: ' #FFFFFF',
    },
  });
  assert.equal(options.theme, 'custom');
  assert.deepEqual(options.customTheme, {
    backgroundColor: '#000000FF',
    searchBarBackgroundColor: '#AABBCCFF',
    textColor: '#FF000080',
    accentColor: '#EA457880',
  });
  for (const key of ['backgroundColor', 'textColor', 'dividerColor']) {
    assert.equal(options[key], undefined);
  }
});

test('every theme field is forwarded, including fields added later', async () => {
  const theme = {
    backgroundColor: '#010203',
    searchBarBackgroundColor: '#040506',
    textColor: '#070809',
    textSecondaryColor: '#0A0B0C',
    searchTextColor: '#0D0E0F',
    placeholderTextColor: '#101112',
    accentColor: '#131415',
    selectionColor: '#161718',
    categoryIconColor: '#191A1B',
    categoryActiveIconColor: '#1C1D1E',
    categoryActiveBackgroundColor: '#1F2021',
    handleColor: '#222324',
    dividerColor: '#252627',
    categoryBarBackgroundColor: '#28292A',
    futureColor: '#2B2C2D',
    backdropOpacity: 0,
  };
  const { customTheme } = await presentedOptions({ theme });
  assert.deepEqual(Object.keys(customTheme).sort(), Object.keys(theme).sort());
  assert.equal(customTheme.futureColor, '#2B2C2DFF');
  assert.equal(customTheme.backdropOpacity, 0);
  const invalid = await presentedOptions({
    theme: { ...theme, backdropOpacity: Number.NaN },
  });
  assert.equal('backdropOpacity' in invalid.customTheme, false);
});

test('Android signed and iOS unsigned processed colours give the same native string', () => {
  const android = loadSource('../src/nativeOptions.ts', {
    'react-native': { processColor: (color) => processColor(color) | 0 },
  });
  for (const color of ['red', '#00000080', '#FFFFFF26', 'transparent', 'hsl(0, 0%, 50%)']) {
    assert.equal(android.nativeColor(color), nativeOptions.nativeColor(color));
  }
  assert.equal(android.nativeColor('red'), '#FF0000FF');
  assert.equal(android.nativeColor('transparent'), '#00000000');
  assert.equal(nativeOptions.nativeColor(undefined), undefined);
  assert.equal(nativeOptions.nativeColor(0xff0000ff), undefined);
});
