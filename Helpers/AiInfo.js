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

// The parts of a limit's rest the popup shows: when it resets, the pace (▲/▼ points) and any
// other percentage (Antigravity's weekly). Arrows and words like "on track" are dropped.
function brief(rest) {
  const all = rest.join(" · ");
  const reset = all.match(/\b(now|\d+d(?: \d+h)?|\d+h(?: \d+m)?|\d+m)\b/);
  const pace = all.match(/([▲▼])\s*(\d+)/);
  return {
    reset: reset ? reset[1] : "",
    pace: pace ? pace[1] + pace[2] : "",
    extra: rest.filter(s => s.includes("%")),
  };
}
