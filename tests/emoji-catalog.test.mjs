import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const catalog = readFileSync(new URL('../ios/emojis.json', import.meta.url), 'utf8');
const items = JSON.parse(catalog).flatMap(section => section.data);

test('the platforms use the same catalog and keycaps have distinct stable IDs', () => {
  const android = readFileSync(new URL('../android/src/main/assets/emojis.json', import.meta.url), 'utf8');
  assert.equal(android, catalog);
  const byId = new Map(items.map(item => [item.id, item]));
  assert.equal(byId.size, items.length);
  assert.equal(byId.get('keycap').emoji, '#️⃣');
  assert.equal(byId.get('keycap_asterisk').emoji, '*️⃣');
});

test('tone templates preserve selectors and cover all people with a standard tone', () => {
  const byGlyph = new Map(items.map(item => [item.emoji, item]));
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
