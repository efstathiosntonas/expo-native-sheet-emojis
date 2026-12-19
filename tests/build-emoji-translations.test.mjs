import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import {
  BUILD_COMMAND,
  CLDR_PACKAGES,
  CLDR_VERSION,
  INSTALL_COMMAND,
  buildLocale,
} from '../scripts/build-emoji-translations.mjs';

const catalog = new Map([
  ['😀', '😀'],
  ['🇹🇭', '🇹🇭'],
]);

function fixture(t, files) {
  const root = mkdtempSync(join(tmpdir(), 'emoji-cldr-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  for (const [pkg, group, locale, annotations] of files) {
    const directory = join(root, pkg, group, locale);
    mkdirSync(directory, { recursive: true });
    writeFileSync(
      join(directory, 'annotations.json'),
      JSON.stringify({ [group]: { annotations } })
    );
  }
  return root;
}

const base = (locale, annotations) => [CLDR_PACKAGES[0], 'annotations', locale, annotations];
const derived = (locale, annotations) => [
  CLDR_PACKAGES[1],
  'annotationsDerived',
  locale,
  annotations,
];

test('a new locale builds from both CLDR packages', (t) => {
  const packages = fixture(t, [
    base('th', { '😀': { default: ['หน้ายิ้ม', 'ยิ้ม'], tts: ['หน้ายิ้มยิงฟัน'] } }),
    derived('th', { '🇹🇭': { default: ['ธง'], tts: ['ธง: ไทย'] } }),
  ]);
  assert.deepEqual(buildLocale(catalog, 'th', packages), {
    '😀': ['หน้ายิ้ม', 'ยิ้ม'],
    '🇹🇭': ['ธง', 'ธง: ไทย'],
  });
});

test('a missing CLDR package explains how to install both packages', (t) => {
  const packages = fixture(t, [base('th', { '😀': { default: ['ยิ้ม'] } })]);
  assert.throws(
    () => buildLocale(catalog, 'th', packages),
    (error) =>
      error.message.includes(CLDR_PACKAGES[1]) &&
      error.message.includes(INSTALL_COMMAND) &&
      error.message.includes(BUILD_COMMAND)
  );
});

test('a locale without keywords for a catalog emoji is rejected', (t) => {
  const packages = fixture(t, [
    base('pt-PT', { '😀': { default: ['sorriso'] } }),
    derived('pt-PT', { '🇵🇹': { default: ['bandeira'] } }),
  ]);
  assert.throws(() => buildLocale(catalog, 'pt-PT', packages), /Missing CLDR keywords for pt-PT 🇹🇭/);
});

test('the documented commands install and use both pinned CLDR packages', () => {
  assert.deepEqual(CLDR_PACKAGES, ['cldr-annotations-full', 'cldr-annotations-derived-full']);
  for (const pkg of CLDR_PACKAGES) assert.ok(INSTALL_COMMAND.includes(pkg + '@' + CLDR_VERSION));
  for (const doc of ['../README.md', '../CONTRIBUTING.md']) {
    const text = readFileSync(new URL(doc, import.meta.url), 'utf8');
    assert.ok(text.includes(INSTALL_COMMAND), doc);
    assert.ok(text.includes(BUILD_COMMAND), doc);
    assert.ok(!text.includes('yarn add --dev cldr-annotations-full'), doc);
  }
});
