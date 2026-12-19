import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { test } from 'node:test';

const translations = new URL('../translations/', import.meta.url);
const readJson = url => JSON.parse(readFileSync(url, 'utf8'));

test('translations use exact catalog keys with no missing or duplicate keywords', () => {
  const sections = readJson(new URL('../ios/emojis.json', import.meta.url));
  const catalog = sections.flatMap(section => section.data.map(item => item.emoji));
  for (const file of readdirSync(translations).filter(name => name.endsWith('.json'))) {
    const map = readJson(new URL(file, translations));
    const omitted = file === 'sv.json' ? ['#️⃣', '*️⃣', '🔟'] : [];
    assert.deepEqual(new Set(Object.keys(map)), new Set(catalog.filter(key => !omitted.includes(key))), file);
    for (const [key, terms] of Object.entries(map)) {
      assert.ok(terms.length && new Set(terms).size === terms.length, file + ' ' + key);
    }
  }
});

test('Spanish keywords include selector sequences and derived country names', () => {
  const es = readJson(new URL('es.json', translations));
  assert.ok(es['❤️'].includes('corazón'));
  assert.ok(es['👩‍⚖️'].includes('jueza'));
  assert.ok(es['1️⃣'].includes('uno'));
  assert.ok(es['🇪🇸'].some(term => term.includes('España')));
});
