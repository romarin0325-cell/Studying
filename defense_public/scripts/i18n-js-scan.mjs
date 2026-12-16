// Finds the Korean string and template literals in one source file and decides which of them are display text.
// Used by i18n-extract.mjs (worksheet rows) and i18n-wrap.mjs (rewrites display text as t(key, {}, ko)).
// Keys for app.js are grouped by the top-level declaration that contains the text: ui.app.<group>.<n>.
const HANGUL = /[가-힣]/;
const HTML = /<\/?[a-zA-Z]/;
const ID_START = /[\p{L}_$]/u;
const ID_PART = /[\p{L}\p{N}_$]/u;
const REGEX_AFTER_KEYWORD = new Set(['return', 'typeof', 'case', 'do', 'else', 'in', 'of', 'instanceof', 'new', 'delete', 'void', 'throw', 'yield', 'await']);
const OPS = ['>>>=', '...', '===', '!==', '**=', '<<=', '>>=', '>>>', '&&=', '||=', '??=', '=>', '==', '!=', '<=', '>=', '&&', '||', '??', '?.', '++', '--', '+=', '-=', '*=', '/=', '%=', '**', '<<', '>>', '&=', '|=', '^='];
const CALLS = 'includes|startsWith|endsWith|indexOf|lastIndexOf|split|replace|replaceAll|match|test|closest|matches|querySelector|querySelectorAll|getAttribute|setAttribute|hasAttribute|removeAttribute|add|remove|toggle|contains|get|has|delete|set';

// Lexes just enough JavaScript to find string and template literals: comments, regex literals and nested ${} are handled.
export function lexLiterals(text) {
  const n = text.length;
  const lits = [];
  let i = 0;
  const toks = [];

  const regexAllowed = () => {
    const p = toks[toks.length - 1];
    if (!p) return true;
    if (p.t === 'p') return !(p.v === ')' || p.v === ']' || p.v === '}');
    if (p.t === 'id') return REGEX_AFTER_KEYWORD.has(p.v);
    return false;
  };

  const readString = q => {
    const s = i;
    i++;
    while (i < n && text[i] !== q && text[i] !== '\n') i += text[i] === '\\' ? 2 : 1;
    i++;
    const tok = {t: 'str', s, e: i};
    toks.push(tok);
    lits.push(tok);
  };

  const readRegex = () => {
    const s = i;
    i++;
    let inClass = false;
    while (i < n && text[i] !== '\n') {
      const c = text[i];
      if (c === '\\') { i += 2; continue; }
      if (inClass) { if (c === ']') inClass = false; }
      else if (c === '[') inClass = true;
      else if (c === '/') break;
      i++;
    }
    i++;
    while (i < n && ID_PART.test(text[i])) i++;
    toks.push({t: 're', s, e: i});
  };

  const readTemplate = () => {
    const s = i;
    const tok = {t: 'tpl', s, e: -1};
    toks.push(tok);
    lits.push(tok);
    i++;
    while (i < n) {
      const c = text[i];
      if (c === '\\') { i += 2; continue; }
      if (c === '`') { i++; break; }
      if (c === '$' && text[i + 1] === '{') {
        i += 2;
        lexCode(true);
        i++;
        continue;
      }
      i++;
    }
    tok.e = i;
  };

  // Reads code until the end of input, or (when stopAtBrace) until the '}' that closes a ${ ... } expression.
  const lexCode = stopAtBrace => {
    let depth = 0;
    while (i < n) {
      const c = text[i];
      if (c === ' ' || c === '\t' || c === '\n' || c === '\r') { i++; continue; }
      if (c === '/' && text[i + 1] === '/') { while (i < n && text[i] !== '\n') i++; continue; }
      if (c === '/' && text[i + 1] === '*') { const j = text.indexOf('*/', i + 2); i = j < 0 ? n : j + 2; continue; }
      if (c === '"' || c === "'") { readString(c); continue; }
      if (c === '`') { readTemplate(); continue; }
      if (c === '/' && regexAllowed()) { readRegex(); continue; }
      if (c === '{') { depth++; toks.push({t: 'p', v: '{', s: i, e: i + 1}); i++; continue; }
      if (c === '}') {
        if (stopAtBrace && depth === 0) return;
        depth--;
        toks.push({t: 'p', v: '}', s: i, e: i + 1});
        i++;
        continue;
      }
      if (/[0-9]/.test(c)) { const s = i; while (i < n && /[0-9A-Za-z_.]/.test(text[i])) i++; toks.push({t: 'num', s, e: i}); continue; }
      if (ID_START.test(c)) { const s = i; while (i < n && ID_PART.test(text[i])) i++; toks.push({t: 'id', v: text.slice(s, i), s, e: i}); continue; }
      const op = OPS.find(o => text.startsWith(o, i)) ?? c;
      toks.push({t: 'p', v: op, s: i, e: i + op.length});
      i += op.length;
    }
  };

  lexCode(false);
  const sorted = lits.sort((a, b) => a.s - b.s);
  sorted.toks = toks;
  return sorted;
}

// Top-level declarations (function, const, let, var) in source order; a literal belongs to the last one before it.
export function topLevelGroups(text) {
  const decls = [];
  const re = /^(?:export\s+)?(?:async\s+)?function\s*\*?\s*([A-Za-z_$][\w$]*)|^(?:export\s+)?(?:const|let|var)\s+([A-Za-z_$][\w$]*)/gm;
  for (const m of text.matchAll(re)) decls.push({at: m.index, name: m[1] ?? m[2]});
  return position => {
    let name = '_top';
    for (const d of decls) { if (d.at > position) break; name = d.name; }
    return name;
  };
}

const lineStart = (text, s) => text.lastIndexOf('\n', s - 1) + 1;

// Decides, for each Hangul literal, whether it is display text (a row) and whether it can be wrapped with t().
export function planLiterals(text) {
  const groupOf = topLevelGroups(text);
  const lits = lexLiterals(text).filter(l => HANGUL.test(text.slice(l.s + 1, l.e - 1)));
  const wrapped = lits.filter(l => /\btx\('[^']*',\s*\{\},\s*$/.test(text.slice(Math.max(0, l.s - 80), l.s)));
  const inside = (l, outer) => outer.s <= l.s && l.e <= outer.e && outer !== l;
  const excluded = l => {
    const before = text.slice(Math.max(0, l.s - 120), l.s).replace(/\s+$/, '');
    const after = text.slice(l.e, l.e + 120).replace(/^\s+/, '');
    const line = text.slice(lineStart(text, l.s), text.indexOf('\n', l.s) < 0 ? text.length : text.indexOf('\n', l.s));
    if (/^import\b/.test(line.trimStart())) return 'import';
    if (/(===|!==|==|!=)$/.test(before) || /^(===|!==|==|!=)/.test(after)) return 'compare';
    if (/\bcase$/.test(before)) return 'case';
    if (/[{,]$/.test(before) && /^:/.test(after)) return 'key';
    if (/\[$/.test(before) && /^\]/.test(after)) return 'index';
    if (new RegExp(`\\b(?:${CALLS})\\s*\\($`).test(before)) return 'call';
    return null;
  };

  const candidates = [];
  for (const l of lits) {
    const why = excluded(l);
    if (why) continue;
    candidates.push(l);
  }
  const outer = candidates.filter(l => !candidates.some(o => inside(l, o)));

  // Keys: numbered per top-level group in source order over the outer rows; stable before and after wrapping.
  const counts = new Map();
  const rows = outer.map(l => {
    const group = groupOf(l.s);
    const n = (counts.get(group) ?? 0) + 1;
    counts.set(group, n);
    const before = text.slice(Math.max(0, l.s - 1), l.s);
    const tagged = l.t === 'tpl' && /[\w$)\]]$/.test(before);
    const html = HTML.test(text.slice(l.s + 1, l.e - 1));
    const alreadyWrapped = wrapped.includes(l);
    const key = `ui.app.${group.replace(/[^\w]/g, '_')}.${n}`;
    const line = text.slice(0, l.s).split('\n').length;
    const body = text.slice(l.s + 1, l.e - 1);
    const reason = tagged ? 'tagged' : html ? 'html' : null;
    return {s: l.s, e: l.e, raw: text.slice(l.s, l.e), body, key, group, line, reason, alreadyWrapped, wrappable: !reason};
  });
  return rows;
}
