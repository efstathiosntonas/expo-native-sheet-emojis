#!/usr/bin/env node

// Refresh tone variants in the manually maintained iOS catalog, then sync Android.
// Usage: node scripts/update-emoji-data.mjs [local path to Unicode 16 emoji-test.txt]
import assert from 'node:assert/strict';
import { copyFileSync, readFileSync, writeFileSync } from 'node:fs';

const ios = new URL('../ios/emojis.json', import.meta.url);
const android = new URL('../android/src/main/assets/emojis.json', import.meta.url);
const source = 'https://unicode.org/Public/emoji/16.0/emoji-test.txt';
const text = process.argv[2] ? readFileSync(process.argv[2], 'utf8') : await (await fetch(source)).text();
assert.match(text, /^# Version: 16\.0$/m);

const modifiers = ['🏻', '🏼', '🏽', '🏾', '🏿'];
const versions = new Map();
const templates = new Map();
for (const line of text.split('\n')) {
  const match = line.match(/; fully-qualified\s+# (\S+) E([\d.]+) /);
  if (!match) continue;
  const [, glyph, version] = match;
  versions.set(glyph, version);
  // One selector applies the same tone to all people in the sequence.
  if (!glyph.includes('🏻')) continue;
  const base = glyph.replaceAll('🏻', '');
  if (/\p{Emoji_Modifier}/u.test(base)) continue;
  templates.set(base.replaceAll('\uFE0F', ''), glyph);
}

const catalog = JSON.parse(readFileSync(ios, 'utf8'));
for (const item of catalog.flatMap(section => section.data)) {
  const template = templates.get(item.emoji.replaceAll('\uFE0F', ''));
  item.toneEnabled = Boolean(template);
  delete item.toneTemplate;
  delete item.toneVersion;
  if (!template) continue;

  // Verify every derived choice against Unicode before shipping a single template.
  const minimum = Math.max(...modifiers.map(modifier => {
    const variant = template.replaceAll('🏻', modifier);
    assert.ok(versions.has(variant), variant);
    return Number(versions.get(variant));
  }));
  item.toneTemplate = template;
  if (minimum > Number(item.v)) item.toneVersion = minimum;
}

writeFileSync(ios, JSON.stringify(catalog));
copyFileSync(ios, android);
