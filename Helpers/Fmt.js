.pragma library

const LEVELS = "▁▂▃▄▅▆▇█";

// values 0–100 → one block per value
function spark(values) {
  return (values || []).map(v => LEVELS[Math.round(Math.max(0, Math.min(100, v)) / 100 * (LEVELS.length - 1))]).join("");
}

// frac 0–1 → filled/empty block strings of total `width`
function meter(frac, width) {
  const on = Math.round(Math.max(0, Math.min(1, frac)) * width);
  return { on: "█".repeat(on), off: "░".repeat(width - on) };
}

function elide(s, n) {
  if (!s) return "";
  return s.length > n ? s.slice(0, n - 1) + "…" : s;
}

function pct(frac) {
  return Math.round(frac * 100) + "%";
}

const DAYS = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"];
function pad2(n) { return String(n).padStart(2, "0"); }

function clock(d) {
  return `${DAYS[d.getDay()]} ${pad2(d.getDate())} ${pad2(d.getHours())}:${pad2(d.getMinutes())}`;
}
