.pragma library

// Fuzzy match for the launcher. Higher is better; null = no match; "" matches everything with 0.
// Tiers: prefix > word start > substring > word-start acronym > subsequence. Inside a tier, earlier and
// shorter wins.
//
// Hot path: prep() a haystack once (lowercase text, its word-start letters, a mask of the letters and
// digits in it), then scoreP() per keystroke. A query char missing from the mask rejects with one AND,
// which is most entries; nothing is allocated per comparison.

function alnum(c) {
  return (c >= 97 && c <= 122) || (c >= 48 && c <= 57);
}

// Bit per a–z, digits share 5 bits; other characters don't filter.
function maskOf(t) {
  let m = 0;
  for (let i = 0; i < t.length; i++) {
    const c = t.charCodeAt(i);
    if (c >= 97 && c <= 122) m |= 1 << (c - 97);
    else if (c >= 48 && c <= 57) m |= 1 << (26 + ((c - 48) % 5));
  }
  return m;
}

// lowered: text is already lowercase. cap: score only the first `cap` characters (long clipboard text).
function prep(text, lowered, cap) {
  let t = lowered ? String(text ?? "") : String(text ?? "").toLowerCase();
  if (cap && t.length > cap) t = t.slice(0, cap);
  let s = "";
  for (let i = 0; i < t.length; i++) if (i === 0 || !alnum(t.charCodeAt(i - 1))) s += t[i];
  return { t, s, m: maskOf(t) };
}

// q must be lowercase. Use qmask(q) once per keystroke and pass it to skip recomputing.
function scoreP(q, p, qm) {
  if (q === "") return 0;
  const t = p.t;
  if (t === "") return null;
  const m = qm ?? maskOf(q);
  if ((p.m & m) !== m) return null;
  const len = Math.min(t.length, 99);

  if (t.startsWith(q)) return 5000 - len;

  const at = t.indexOf(q);
  if (at > 0) {
    const wordStart = !alnum(t.charCodeAt(at - 1));
    return (wordStart ? 4000 : 3000) - Math.min(at, 99) * 2 - len / 10;
  }

  // Acronym: every query char starts a word, in order ("gc" → Google Chrome).
  if (subseqGaps(q, p.s) !== null) return 2000 - len;

  const gaps = subseqGaps(q, t);
  return gaps === null ? null : 1000 - Math.min(gaps, 500) - len / 10;
}

function qmask(q) {
  return maskOf(q);
}

// Characters skipped between matches when q is a subsequence of t, else null.
function subseqGaps(q, t) {
  let i = 0,
    gaps = 0,
    last = -1;
  for (let j = 0; j < t.length && i < q.length; j++) {
    if (t.charCodeAt(j) !== q.charCodeAt(i)) continue;
    if (last >= 0) gaps += j - last - 1;
    last = j;
    i++;
  }
  return i === q.length ? gaps : null;
}

// Best score over prepped [title, ...others]; other fields count for a third.
function bestP(q, preps, qm) {
  const m = qm ?? maskOf(q);
  let top = null;
  for (let i = 0; i < preps.length; i++) {
    const s = scoreP(q, preps[i], m);
    if (s === null) continue;
    const v = i === 0 ? s : s / 3;
    if (top === null || v > top) top = v;
  }
  return top;
}

// One-off forms (tests, small lists): prepare on the fly.
function score(query, text, lowered) {
  return scoreP(String(query ?? "").toLowerCase(), prep(text, lowered));
}

function best(query, fields, lowered) {
  return bestP(
    String(query ?? "").toLowerCase(),
    fields.map(f => prep(f, lowered)),
  );
}

// Search narrowing. A query can only match what its prefixes matched, so keep each searched query's
// hits along the current prefix chain: typing on and backspacing both rescore just those.
//   const n = narrow();  per keystroke: const cands = pool(n, ql, all, gen); ...; keep(n, ql, hits)
// gen: bump when the data or anything searched (a link card's title) changes.
function narrow() {
  return { stack: [], gen: 0 };
}

function pool(n, ql, all, gen) {
  if (n.gen !== gen) {
    n.stack = [];
    n.gen = gen;
  }
  while (n.stack.length && !ql.startsWith(n.stack[n.stack.length - 1].q)) n.stack.pop();
  return n.stack.length && ql !== "" ? n.stack[n.stack.length - 1].hits : all;
}

function keep(n, ql, hits) {
  if (ql === "") return;
  const top = n.stack[n.stack.length - 1];
  if (top && top.q === ql) top.hits = hits;
  else n.stack.push({ q: ql, hits });
}
