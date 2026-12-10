.pragma library

// Splits an AI collector tooltip into rows for the usage popup. The first line names the provider;
// each "Label  N%  ·  reset  ·  pace" line is a limit; any other line is a note.
function parse(tooltip) {
  const lines = String(tooltip ?? "")
    .split("\n")
    .map(l => l.trim())
    .filter(Boolean);
  const out = { title: lines[0] ?? "", rows: [], notes: [] };
  for (const l of lines.slice(1)) {
    const m = l.match(/^(.*?)\s+(\d+)%\s*(.*)$/);
    if (!m) {
      out.notes.push(l);
      continue;
    }
    const rest = m[3]
      .split("·")
      .map(s => s.trim())
      .filter(Boolean);
    out.rows.push({ label: m[1].trim(), pct: Number(m[2]), rest });
  }
  return out;
}
