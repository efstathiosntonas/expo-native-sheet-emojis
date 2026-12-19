import assert from 'node:assert/strict';
import fs, { readFileSync } from 'node:fs';
import { syncBuiltinESMExports } from 'node:module';
import { test } from 'node:test';

const catalog = readFileSync(new URL('../ios/emojis.json', import.meta.url), 'utf8');
const items = JSON.parse(catalog).flatMap((section) => section.data);

test('the platforms use the same catalog and keycaps have distinct stable IDs', () => {
  const android = readFileSync(
    new URL('../android/src/main/assets/emojis.json', import.meta.url),
    'utf8'
  );
  assert.equal(android, catalog);
  const byId = new Map(items.map((item) => [item.id, item]));
  assert.equal(byId.size, items.length);
  assert.equal(byId.get('keycap').emoji, '#️⃣');
  assert.equal(byId.get('keycap_asterisk').emoji, '*️⃣');
});

test('tone templates preserve selectors and cover all people with a standard tone', () => {
  assert.equal(items.filter((item) => item.toneEnabled).length, 323);
  const byGlyph = new Map(items.map((item) => [item.emoji, item]));
  assert.equal(byGlyph.get('👋').toneTemplate, '👋🏻');
  assert.equal(byGlyph.get('✌️').toneTemplate, '✌🏻');
  assert.equal(byGlyph.get('🕵️‍♂️').toneTemplate, '🕵🏻‍♂️');
  assert.equal(byGlyph.get('👩‍❤️‍👨').toneTemplate, '👩🏻‍❤️‍👨🏻');
  assert.equal(byGlyph.get('🧑‍🤝‍🧑').toneTemplate, '🧑🏻‍🤝‍🧑🏻');
  assert.equal(byGlyph.get('👨‍👩‍👦').toneEnabled, false);
  assert.equal(byGlyph.get('🤝').toneVersion, 14);

  for (const { emoji, toneEnabled, toneTemplate } of items) {
    assert.equal(Boolean(toneTemplate), toneEnabled, emoji);
    if (!toneEnabled) continue;
    assert.equal(toneTemplate.replace(/[🏻\uFE0F]/gu, ''), emoji.replaceAll('\uFE0F', ''));
    for (const tone of ['🏻', '🏼', '🏽', '🏾', '🏿']) {
      const glyph = toneTemplate.replaceAll('🏻', tone);
      assert.ok(glyph.includes(tone));
      assert.match(glyph, /^\p{RGI_Emoji}$/v);
    }
  }
});

test('the updater rejects incomplete Unicode data before writing either catalog', async (t) => {
  const write = t.mock.method(fs, 'writeFileSync', () => {});
  const copy = t.mock.method(fs, 'copyFileSync', () => {});
  syncBuiltinESMExports();
  t.after(() => {
    t.mock.restoreAll();
    syncBuiltinESMExports();
  });

  const header = '# Version: 16.0\n';
  const rows = items.flatMap(({ toneTemplate, toneVersion, v }) => {
    if (!toneTemplate) return [];
    return ['🏻', '🏼', '🏽', '🏾', '🏿']
      .map((tone) => toneTemplate.replaceAll('🏻', tone))
      .filter((glyph) => glyph !== '👋🏻')
      .map((glyph) => `; fully-qualified # ${glyph} E${toneVersion ?? v} variant`);
  });
  assert.equal(rows.length, 1614);
  for (const [name, response, error] of [
    ['header', new Response(header), /Incomplete or modified Unicode/],
    ['missing-wave', new Response(header + rows.join('\n')), /Incomplete or modified Unicode/],
    ['unavailable', new Response(null, { status: 503 }), /HTTP 503/],
  ]) {
    const request = t.mock.method(globalThis, 'fetch', async () => response);
    await assert.rejects(import(`../scripts/update-emoji-data.mjs?${name}`), error);
    request.mock.restore();
    assert.equal(write.mock.callCount(), 0);
    assert.equal(copy.mock.callCount(), 0);
  }
});
