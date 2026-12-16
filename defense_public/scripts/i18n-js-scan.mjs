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

// A call made by i18n-wrap: tx('KEY', {vars}, ...). Vars may hold one level of braces (an object or a block).
const WRAP_PREFIX = /\btx\('([^']*)',\s*\{(?:[^{}]|\{[^{}]*\})*\},\s*$/;
const wrapPrefix = (text, s) => WRAP_PREFIX.exec(text.slice(Math.max(0, s - 1000), s));

// Index of the '}' that closes a ${ expression starting at i. Strings and nested templates inside it are skipped.
function exprEnd(src, i) {
  let depth = 0;
  while (i < src.length) {
    const c = src[i];
    if (c === '"' || c === "'") { i++; while (i < src.length && src[i] !== c) i += src[i] === '\\' ? 2 : 1; i++; continue; }
    if (c === '`') { i = templateEnd(src, i); continue; }
    if (c === '{') depth++;
    else if (c === '}') { if (depth === 0) return i; depth--; }
    i++;
  }
  throw new Error('unclosed ${ in template literal');
}

// Index just after the backtick that closes the template starting at i.
function templateEnd(src, i) {
  i++;
  while (i < src.length) {
    const c = src[i];
    if (c === '\\') { i += 2; continue; }
    if (c === '`') return i + 1;
    if (c === '$' && src[i + 1] === '{') { i = exprEnd(src, i + 2) + 1; continue; }
    i++;
  }
  throw new Error('unclosed template literal');
}

// Splits a template literal (raw text with its backticks) into its text parts and its ${} expressions.
export function splitTemplate(raw) {
  const parts = [];
  const exprs = [];
  let cur = '';
  let i = 1;
  while (i < raw.length) {
    const c = raw[i];
    if (c === '\\') { cur += raw.slice(i, i + 2); i += 2; continue; }
    if (c === '`') break;
    if (c === '$' && raw[i + 1] === '{') {
      const end = exprEnd(raw, i + 2);
      parts.push(cur);
      cur = '';
      exprs.push(raw.slice(i + 2, end));
      i = end + 1;
      continue;
    }
    cur += c;
    i++;
  }
  parts.push(cur);
  return {parts, exprs};
}

// Turns a template with values into a t() call body: `${cpOf(id)}` becomes {v1} with vars {v1: cpOf(id)}; a plain
// identifier keeps its name ({top}). Returns {vars, body} for the call tx('KEY', vars, `body`).
export function placeholderForm(raw) {
  const {parts, exprs} = splitTemplate(raw);
  if (!exprs.length) return null;
  const idents = new Set(exprs.map(e => e.trim()).filter(e => /^[A-Za-z_][A-Za-z0-9_]*$/.test(e)));
  const names = new Map(); // expression text -> placeholder name
  let k = 0;
  const entries = [];
  const used = new Set();
  const placeholders = exprs.map(e => {
    const t = e.trim();
    if (!names.has(t)) {
      let name;
      if (/^[A-Za-z_][A-Za-z0-9_]*$/.test(t) && !used.has(t)) name = t;
      else { do name = `v${++k}`; while (idents.has(name) || used.has(name)); }
      used.add(name);
      names.set(t, name);
      entries.push(name === t ? name : `${name}: ${t}`);
    }
    return names.get(t);
  });
  let body = parts[0];
  placeholders.forEach((name, i) => { body += `{${name}}` + parts[i + 1]; });
  return {vars: `{${entries.join(', ')}}`, body};
}

// Decides, for each Hangul literal, whether it is display text (a row) and whether it can be wrapped with t().
// Each row: key, outer (not inside another display literal, so a pass of i18n-wrap can wrap it), wrappable, alreadyWrapped.
// Keys: a wrapped call keeps its key. An unwrapped outer row takes its position among the outer rows of its group
// (the numbering the worksheets always used), unless that number is taken; then, or for a literal nested in a value
// of a wrapped call, it takes the next free number. So rerunning the wrap never reuses a key.
export function planLiterals(text) {
  const groupOf = topLevelGroups(text);
  const allLits = lexLiterals(text);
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

  // A literal already inside a wrapped call (its body): it stays a row even when its Korean moved into a value.
  const pres = new Map(allLits.map(l => [l, wrapPrefix(text, l.s)]));
  const valueParts = [];
  for (const [l, pre] of pres) if (pre) valueParts.push([l.s - pre[0].length, l.s]);
  const inValues = l => valueParts.some(([a, b]) => a <= l.s && l.s < b);
  const isDisplay = l => HANGUL.test(text.slice(l.s + 1, l.e - 1)) && !excluded(l);
  const candidates = allLits.filter(l => pres.get(l) || isDisplay(l));

  const position = new Map();
  const info = candidates.map(l => {
    const group = groupOf(l.s).replace(/[^\w]/g, '_');
    const outer = !candidates.some(o => inside(l, o));
    const counted = outer && !inValues(l);
    let at = 0;
    if (counted) { at = (position.get(group) ?? 0) + 1; position.set(group, at); }
    return {l, group, pre: pres.get(l), outer, counted, at};
  });

  // Phase 1: wrapped calls keep their keys, and each counted row takes its position if that number is free.
  // Phase 2: the rest (nested rows, rows whose position is taken) take the next free number, so they never steal one.
  const used = new Map();
  const usedOf = g => { if (!used.has(g)) used.set(g, new Set()); return used.get(g); };
  const keys = new Map();
  for (const m of text.matchAll(/\btx\('ui\.app\.(\w+)\.(\d+)'/g)) usedOf(m[1]).add(Number(m[2]));
  for (const it of info) if (it.pre) keys.set(it.l, it.pre[1]);
  for (const it of info) {
    if (keys.has(it.l) || !it.counted) continue;
    const taken = usedOf(it.group);
    if (!taken.has(it.at)) { taken.add(it.at); keys.set(it.l, `ui.app.${it.group}.${it.at}`); }
  }
  for (const it of info) {
    if (keys.has(it.l)) continue;
    const taken = usedOf(it.group);
    let n = Math.max(0, ...taken) + 1;
    while (taken.has(n)) n++;
    taken.add(n);
    keys.set(it.l, `ui.app.${it.group}.${n}`);
  }

  return info.map(it => {
    const key = keys.get(it.l);
    const l = it.l;
    const before = text.slice(Math.max(0, l.s - 1), l.s);
    const tagged = l.t === 'tpl' && /[\w$)\]]$/.test(before);
    const html = HTML.test(text.slice(l.s + 1, l.e - 1));
    const reason = tagged ? 'tagged' : html ? 'html' : null;
    const line = text.slice(0, l.s).split('\n').length;
    return {
      s: l.s, e: l.e, kind: l.t, raw: text.slice(l.s, l.e), body: text.slice(l.s + 1, l.e - 1),
      key, group: it.group, line, reason, outer: it.outer, alreadyWrapped: !!it.pre, wrappable: !reason,
    };
  });
}
