import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { test } from 'node:test';

const translations = new URL('../translations/', import.meta.url);
const readJson = (url) => JSON.parse(readFileSync(url, 'utf8'));

function assertSupportedFiles(files) {
  const locales = 'ca cs de el en es fi fr hi hu it ja ko nl pl pt ru sv tr uk zh'.split(' ');
  assert.deepEqual(new Set(files), new Set(locales.map((locale) => locale + '.json')));
}

function assertKeywords(terms, label) {
  assert.ok(Array.isArray(terms) && terms.length > 0, label + ' needs a nonempty keyword array');
  assert.ok(
    terms.every((term) => typeof term === 'string' && term.trim().length > 0),
    label + ' needs nonblank strings'
  );
  assert.equal(new Set(terms).size, terms.length, label + ' has duplicate keywords');
}

test('all supported translations use exact catalog keys and valid keywords', () => {
  const files = readdirSync(translations).filter((name) => name.endsWith('.json'));
  assertSupportedFiles(files);
  const sections = readJson(new URL('../ios/emojis.json', import.meta.url));
  const catalog = sections.flatMap((section) => section.data.map((item) => item.emoji));
  for (const file of files) {
    const map = readJson(new URL(file, translations));
    const omitted = file === 'sv.json' ? ['#️⃣', '*️⃣', '🔟'] : [];
    const expected = catalog.filter((key) => !omitted.includes(key));
    assert.deepEqual(new Set(Object.keys(map)), new Set(expected), file);
    for (const [key, terms] of Object.entries(map)) {
      assertKeywords(terms, file + ' ' + key);
    }
  }
});

test('translation checks reject missing locales and malformed keyword lists', () => {
  assert.throws(() => assertSupportedFiles(['es.json']), assert.AssertionError);
  for (const terms of ['Hola', null, [], ['hola', 1], ['hola', '  '], ['hola', 'hola']]) {
    assert.throws(
      () => assertKeywords(terms, 'es.json 😀'),
      assert.AssertionError,
      JSON.stringify(terms)
    );
  }
});

test('Spanish keywords include selector sequences and derived country names', () => {
  const es = readJson(new URL('es.json', translations));
  assert.ok(es['❤️'].includes('corazón'));
  assert.ok(es['👩‍⚖️'].includes('jueza'));
  assert.ok(es['1️⃣'].includes('uno'));
  assert.ok(es['🇪🇸'].some((term) => term.includes('España')));
});
