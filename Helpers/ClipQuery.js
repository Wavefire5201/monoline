.pragma library

// Clipboard search over the SQLite history (scripts/clip-db). A query is fzf terms plus optional filters:
// "type:image", "type:link" (text, link, color, file, image; a prefix is enough) and "app:kitty" (part
// of the app's class). Each term must appear as a subsequence of the entry's full text.

const KINDS = ["text", "link", "color", "file", "image"];
const COLS = "id, mime, kind, preview, bytes, w, h, chars, words, lines, app, last_at, pinned_at";
const ORDER = "ORDER BY pinned_at IS NULL, pinned_at DESC, last_at DESC, id DESC";

function parse(q) {
  const out = { terms: [], text: "", kind: "", app: "" };
  for (const tok of String(q ?? "")
    .toLowerCase()
    .split(/\s+/)) {
    if (!tok) continue;
    const f = tok.match(/^(type|app):(.*)$/);
    const kind = f?.[1] === "type" && f[2] ? KINDS.find(k => k.startsWith(f[2])) : undefined;
    if (kind) out.kind = kind;
    else if (f?.[1] === "app" && f[2]) out.app = f[2];
    else if (!f || f[2]) out.terms.push(tok); // "type:" or "app:" still being typed filters nothing yet
  }
  out.text = out.terms.join(" ");
  return out;
}

function filtered(p) {
  return !!(p.kind || p.app);
}

// An SQL string literal; SQLite has no backslash escapes, so doubling quotes is the whole job.
function quote(s) {
  return `'${String(s).replace(/'/g, "''")}'`;
}

function esc(ch) {
  return ch === "%" || ch === "_" || ch === "\\" ? `\\${ch}` : ch;
}

// "abc" → "%a%b%c%": the characters in order, anything between.
function subseq(term) {
  let p = "%";
  for (const ch of term) p += `${esc(ch)}%`;
  return p;
}

function where(p) {
  const c = [];
  if (p.kind) c.push(`kind = ${quote(p.kind)}`);
  if (p.app) c.push(`lower(app) LIKE ${quote(`%${[...p.app].map(esc).join("")}%`)} ESCAPE '\\'`);
  for (const t of p.terms) c.push(`search LIKE ${quote(subseq(t))} ESCAPE '\\'`);
  return c.length ? `WHERE ${c.join(" AND ")}` : "";
}

// The newest entries (pins first), each with the total count.
function recent(limit) {
  return `SELECT ${COLS}, (SELECT count(*) FROM clips) AS total FROM clips ${ORDER} LIMIT ${limit | 0}`;
}

function search(p, limit) {
  return `SELECT ${COLS} FROM clips ${where(p)} ${ORDER} LIMIT ${limit | 0}`;
}

// The filters, applied to an entry already in memory.
function matches(p, x) {
  return (
    (!p.kind || x.kind === p.kind) &&
    (!p.app ||
      String(x.app ?? "")
        .toLowerCase()
        .includes(p.app))
  );
}

// cliphist's size format: "512 B", "12 KiB", "3 MiB".
function size(bytes) {
  const units = ["B", "KiB", "MiB", "GiB"];
  let n = Math.max(0, Number(bytes) || 0);
  let i = 0;
  while (n >= 1024 && i < units.length - 1) {
    n /= 1024;
    i++;
  }
  return `${Math.round(n)} ${units[i]}`;
}
