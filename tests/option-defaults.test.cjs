'use strict';

const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { test } = require('node:test');

const root = join(__dirname, '..');
const read = (path) => readFileSync(join(root, path), 'utf8');

const options = [
  'columns',
  'emojiSize',
  'recentLimit',
  'showSearch',
  'showRecents',
  'enableSkinTones',
  'enableHaptics',
  'gestureEnabled',
  'enableAnimations',
  'categoryBarPosition',
];

const readmeTables = {
  EmojiSheetView: options.filter((name) => name !== 'gestureEnabled'),
  EmojiSheetPresentOptions: options,
  'Configuration Props': options,
};

function normalize(value) {
  return value
    .trim()
    .replace(/^`(.*)`$/, '$1')
    .replace(/^(['"])(.*)\1$/, '$2')
    .replace(/^(\d+(?:\.\d+)?)f$/, '$1');
}

function kotlinDefaults() {
  const source = read('android/src/main/java/expo/community/modules/emojisheet/PickerInputs.kt');
  return Object.fromEntries(
    options.map((name) => {
      const line = source.split('\n').find((text) => text.includes(`fun ${name}(`));
      const match = line && line.match(/\?:\s*(\S+)\s*$/);
      assert.ok(match, `PickerInputs.kt has no default for ${name}`);
      return [name, normalize(match[1])];
    })
  );
}

function swiftDefaults() {
  const source = read('ios/PickerInputs.swift');
  return Object.fromEntries(
    options.map((name) => {
      const start = source.indexOf(`static func ${name}(`);
      assert.notEqual(start, -1, `PickerInputs.swift has no function for ${name}`);
      const end = source.indexOf('static func', start + 1);
      const body = source.slice(start, end === -1 ? undefined : end);
      const match = body.match(/else \{ return ([^\s}]+) \}/) || body.match(/\?\?\s*([^\s)}]+)/);
      assert.ok(match, `PickerInputs.swift has no default for ${name}`);
      return [name, normalize(match[1])];
    })
  );
}

function splitRow(line) {
  return line
    .trim()
    .replace(/^\||\|$/g, '')
    .split(/(?<!\\)\|/)
    .map((cell) => cell.trim());
}

function readmeDefaults() {
  const tables = {};
  let heading = null;
  let defaultColumn = -1;
  for (const line of read('README.md').split('\n')) {
    const title = line.match(/^#{2,3}\s+(.*)$/);
    if (title) {
      heading = title[1].trim();
      defaultColumn = -1;
      continue;
    }
    if (!line.startsWith('|') || !(heading in readmeTables)) continue;
    const cells = splitRow(line);
    if (defaultColumn === -1) {
      defaultColumn = cells.indexOf('Default');
      continue;
    }
    if (/^-+$/.test(cells[0])) continue;
    tables[heading] ??= {};
    tables[heading][cells[0]] = normalize(cells[defaultColumn]);
  }
  return tables;
}

test('Kotlin and Swift PickerInputs share every option default', () => {
  assert.deepEqual(swiftDefaults(), kotlinDefaults());
});

test('README option tables document the native defaults', () => {
  const native = kotlinDefaults();
  const tables = readmeDefaults();
  for (const [heading, names] of Object.entries(readmeTables)) {
    assert.ok(tables[heading], `README has no ${heading} table`);
    for (const name of names) {
      assert.equal(tables[heading][name], native[name], `${heading} documents ${name}`);
    }
  }
});
