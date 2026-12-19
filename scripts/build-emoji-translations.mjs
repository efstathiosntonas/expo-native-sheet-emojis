#!/usr/bin/env node

// CLDR 48 matches the Unicode 16 catalog and its previously published translations.
// npm install --prefix /tmp/emoji-cldr --ignore-scripts cldr-annotations-full@48.0.0 cldr-annotations-derived-full@48.0.0
// node scripts/build-emoji-translations.mjs /tmp/emoji-cldr/node_modules
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('../', import.meta.url));
const PACKAGES = process.argv[2] ?? join(ROOT, 'node_modules');
const TRANSLATIONS_DIR = join(ROOT, 'translations');

const SUPPORTED_LOCALES = [
  'ca',
  'cs',
  'de',
  'el',
  'en',
  'es',
  'fi',
  'fr',
  'hi',
  'hu',
  'it',
  'ja',
  'ko',
  'nl',
  'pl',
  'pt',
  'ru',
  'sv',
  'tr',
  'uk',
  'zh',
];

// Match the fallback in both native pickers, while emitting their exact catalog key.
function stripSelectors(emoji) {
  return emoji.replace(/[\uFE0E\uFE0F]/g, '');
}

function loadCatalog() {
  const sections = JSON.parse(readFileSync(join(ROOT, 'ios', 'emojis.json'), 'utf8'));
  const catalog = new Map();
  for (const { data } of sections) {
    for (const { emoji } of data) {
      const key = stripSelectors(emoji);
      if (catalog.has(key)) {
        throw new Error('Ambiguous catalog keys: ' + catalog.get(key) + ' and ' + emoji);
      }
      catalog.set(key, emoji);
    }
  }
  return catalog;
}

function readAnnotations(pkg, group, locale) {
  const file = join(PACKAGES, pkg, group, locale, 'annotations.json');
  try {
    const data = JSON.parse(readFileSync(file, 'utf8'));
    const entries = Object.entries(data[group].annotations);
    if (!entries.length) throw new Error('Empty annotations');
    return entries;
  } catch (error) {
    throw new Error('Cannot read ' + file, { cause: error });
  }
}

function buildLocale(catalog, locale) {
  const base = readAnnotations('cldr-annotations-full', 'annotations', locale);
  const derived = readAnnotations('cldr-annotations-derived-full', 'annotationsDerived', locale);
  const keywords = new Map();

  for (const entries of [base, derived]) {
    for (const [source, entry] of entries) {
      const emoji = catalog.get(stripSelectors(source));
      if (!emoji) continue;
      const terms = keywords.get(emoji) ?? new Set();
      // Derived flag keywords often contain only "flag". The name contains the country.
      const lists = entries === derived ? [entry.default, entry.tts ?? []] : [entry.default];
      for (const list of lists) {
        if (!Array.isArray(list) || !list.every(term => typeof term === 'string' && term.trim())) {
          throw new Error('Invalid CLDR keywords for ' + locale + ' ' + source);
        }
        for (const term of list) terms.add(term);
      }
      if (terms.size) keywords.set(emoji, terms);
    }
  }

  // CLDR 48 does not supply these Swedish keycap annotations.
  const optional = locale === 'sv' ? ['#️⃣', '*️⃣', '🔟'] : [];
  const missing = [...catalog.values()].filter(emoji => !keywords.has(emoji) && !optional.includes(emoji));
  if (missing.length) throw new Error('Missing CLDR keywords for ' + locale + ' ' + missing.join(' '));
  return Object.fromEntries([...keywords].map(([emoji, terms]) => [emoji, [...terms]]));
}

const catalog = loadCatalog();
// Validate every locale before replacing any shipped files.
const output = SUPPORTED_LOCALES.map(locale => [locale, buildLocale(catalog, locale)]);
mkdirSync(TRANSLATIONS_DIR, { recursive: true });
for (const [locale, keywords] of output) {
  writeFileSync(join(TRANSLATIONS_DIR, locale + '.json'), JSON.stringify(keywords));
  console.log(locale, Object.keys(keywords).length, 'emoji');
}
