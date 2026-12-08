.pragma library

// Fuzzy match for the launcher. Higher is better; null = no match; "" matches everything with 0.
// Tiers: prefix > word start > substring > word-start acronym > subsequence. Inside a tier, earlier and
// shorter wins.
// lowered: text is already lowercase (the launcher caches lowercased haystacks).
function score(query, text, lowered) {
  const q = String(query ?? "").toLowerCase();
  const t = lowered ? (text ?? "") : String(text ?? "").toLowerCase();
  if (q === "") return 0;
  if (t === "") return null;
  const len = Math.min(t.length, 99);

  if (t.startsWith(q)) return 5000 - len;

  const at = t.indexOf(q);
  if (at > 0) {
    const wordStart = !/[a-z0-9]/.test(t[at - 1]);
    return (wordStart ? 4000 : 3000) - Math.min(at, 99) * 2 - len / 10;
  }

  // Acronym: every query char starts a word, in order ("gc" → Google Chrome).
  const starts = [...t].map((c, i) => i === 0 || !/[a-z0-9]/.test(t[i - 1]) ? c : "").join("");
  if (subseqGaps(q, starts) !== null) return 2000 - len;

  const gaps = subseqGaps(q, t);
  return gaps === null ? null : 1000 - Math.min(gaps, 500) - len / 10;
}

// Characters skipped between matches when q is a subsequence of t, else null.
function subseqGaps(q, t) {
  let i = 0, gaps = 0, last = -1;
  for (let j = 0; j < t.length && i < q.length; j++) {
    if (t[j] !== q[i]) continue;
    if (last >= 0) gaps += j - last - 1;
    last = j;
    i++;
  }
  return i === q.length ? gaps : null;
}

// Best score over [title, ...others]; other fields count for a third.
function best(query, fields, lowered) {
  let top = null;
  fields.forEach((f, i) => {
    const s = score(query, f, lowered);
    if (s === null) return;
    const v = i === 0 ? s : s / 3;
    if (top === null || v > top) top = v;
  });
  return top;
}
