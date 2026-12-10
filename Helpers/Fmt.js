.pragma library

const LEVELS = "▁▂▃▄▅▆▇█";

// values 0–100 → one block per value
function spark(values) {
  return (values || [])
    .map(v => LEVELS[Math.round((Math.max(0, Math.min(100, v)) / 100) * (LEVELS.length - 1))])
    .join("");
}

const EIGHTHS = " ▏▎▍▌▋▊▉";

// frac 0–1 → filled/empty block strings of total `width`, to an eighth of a cell
function meter(frac, width) {
  const e = Math.round(Math.max(0, Math.min(1, frac)) * width * 8);
  const full = Math.floor(e / 8),
    part = e % 8;
  return { on: "█".repeat(full) + (part ? EIGHTHS[part] : ""), off: "░".repeat(width - full - (part ? 1 : 0)) };
}

function elide(s, n) {
  if (!s) return "";
  return s.length > n ? s.slice(0, n - 1) + "…" : s;
}

const DAYS = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"];
function pad2(n) {
  return String(n).padStart(2, "0");
}

// "mon 07 19:52", or with h12 "mon 07 7:52pm".
function clock(d, h12) {
  const day = `${DAYS[d.getDay()]} ${pad2(d.getDate())} `,
    h = d.getHours(),
    m = pad2(d.getMinutes());
  return h12 ? `${day}${h % 12 || 12}:${m}${h < 12 ? "am" : "pm"}` : `${day}${pad2(h)}:${m}`;
}

var MONTHS = [
  "january",
  "february",
  "march",
  "april",
  "may",
  "june",
  "july",
  "august",
  "september",
  "october",
  "november",
  "december",
];

function monthName(y, m) {
  return MONTHS[m] + " " + y;
}

// ISO 8601 week: the week with the year's first Thursday is week 1.
function isoWeek(d) {
  var t = new Date(d.getFullYear(), d.getMonth(), d.getDate());
  t.setDate(t.getDate() + 3 - ((t.getDay() + 6) % 7)); // Thursday of this week
  var jan4 = new Date(t.getFullYear(), 0, 4);
  return 1 + Math.round(((t - jan4) / 86400000 - 3 + ((jan4.getDay() + 6) % 7)) / 7);
}

function dayOfYear(d) {
  return (
    Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(d.getFullYear(), 0, 1)) / 86400000) + 1
  );
}

// 6 rows of {week, days: [{d, off, y, m}]}, Monday first; off is -1/0/1 for the previous/this/next month.
function monthGrid(y, m) {
  var first = new Date(y, m, 1);
  var start = new Date(y, m, 1 - ((first.getDay() + 6) % 7));
  var rows = [];
  for (var r = 0; r < 6; r++) {
    var days = [];
    for (var c = 0; c < 7; c++) {
      var d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + r * 7 + c);
      var off = d.getFullYear() * 12 + d.getMonth() - (y * 12 + m);
      days.push({ d: d.getDate(), off: off, y: d.getFullYear(), m: d.getMonth() });
    }
    rows.push({ week: isoWeek(new Date(days[0].y, days[0].m, days[0].d)), days: days });
  }
  return rows;
}

// epoch seconds -> "today 14:32 · 3 min ago", "yesterday 22:00 · 16 h ago", "tue 1 dec 08:00 · 7 d ago"
function when(epoch, nowMs) {
  const d = new Date(epoch * 1000),
    now = new Date(nowMs);
  const hm = pad2(d.getHours()) + ":" + pad2(d.getMinutes());
  const day0 = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
  const days = Math.round((day0(now) - day0(d)) / 86400000);
  const label =
    days === 0
      ? "today"
      : days === 1
        ? "yesterday"
        : `${DAYS[d.getDay()]} ${d.getDate()} ${MONTHS[d.getMonth()].slice(0, 3)}`;
  return `${label} ${hm} · ${ago(Math.round(nowMs / 1000 - epoch))}`;
}

// seconds since -> "just now", "3 min ago", "5 h ago", "7 d ago"
function ago(s) {
  if (s < 60) return "just now";
  if (s < 3600) return `${Math.floor(s / 60)} min ago`;
  if (s < 86400) return `${Math.floor(s / 3600)} h ago`;
  return `${Math.floor(s / 86400)} d ago`;
}

// seconds -> "1:23"
function mmss(s) {
  const t = Math.max(0, Math.floor(s));
  return `${Math.floor(t / 60)}:${pad2(t % 60)}`;
}
