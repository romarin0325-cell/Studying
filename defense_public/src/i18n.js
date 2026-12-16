// Japanese UI overlay. Korean stays the default and the source files keep their Korean text.
// t(key, vars, ko): `ko` is the Korean text at the call site. The Japanese text comes from src/i18n/ja.json
// when that key has a non-empty value; otherwise the Korean text is shown. {name} placeholders take `vars`.
// The language is kept under its own storage key, outside the save file, so the save format does not change.
import {josa as josaKo} from './josa.js';
import JA from './i18n/ja.json' with {type: 'json'};

export const LANG_KEY = 'astra.star-garden.public.lang.v1';
export const LANGS = Object.freeze(['ko', 'ja']);

export function readLang(storage = globalThis.localStorage) {
  try {
    const saved = storage?.getItem(LANG_KEY);
    return LANGS.includes(saved) ? saved : 'ko';
  } catch {
    return 'ko';
  }
}

export function writeLang(lang, storage = globalThis.localStorage) {
  if (!LANGS.includes(lang)) throw new Error('Unknown language: ' + lang);
  storage.setItem(LANG_KEY, lang);
}

export function createI18n(table = JA) {
  let lang = 'ko';
  return {
    get lang() {
      return lang;
    },
    setLang(next) {
      if (!LANGS.includes(next)) throw new Error('Unknown language: ' + next);
      lang = next;
    },
    t(key, vars = {}, ko = '') {
      const ja = lang === 'ja' ? table[key] : '';
      const text = ja || ko;
      return text.replace(/\{(\w+)\}/g, (whole, name) => (Object.hasOwn(vars, name) ? String(vars[name]) : whole));
    },
    // A name with a Korean particle. Japanese has no such particle here, so the name is returned as it is.
    josa(word, pair) {
      return lang === 'ja' ? word : josaKo(word, pair);
    },
  };
}

export const i18n = createI18n();
export const t = (key, vars, ko) => i18n.t(key, vars, ko);
