'use strict';

const assert = require('node:assert/strict');
const { readFileSync, readdirSync } = require('node:fs');
const { join } = require('node:path');
const { test } = require('node:test');

const sourceDir = join(
  __dirname,
  '..',
  'android',
  'src',
  'main',
  'java',
  'expo',
  'community',
  'modules',
  'emojisheet'
);
const read = (name) => readFileSync(join(sourceDir, name), 'utf8');
const count = (source, token) => source.split(token).length - 1;

test('every Android emoji glyph view draws with an opaque text color', () => {
  const glyphViewFiles = readdirSync(sourceDir)
    .filter((name) => name.endsWith('.kt'))
    .filter((name) => read(name).includes('AppCompatTextView('))
    .sort();

  assert.deepEqual(glyphViewFiles, ['EmojiGridAdapter.kt', 'EmojiSkinTonePicker.kt']);

  for (const name of glyphViewFiles) {
    const source = read(name);
    assert.equal(
      count(source, 'EmojiGlyph.applyOpaqueStyle('),
      count(source, 'AppCompatTextView('),
      `${name} must style every emoji view it creates with EmojiGlyph.applyOpaqueStyle`
    );
  }
});
