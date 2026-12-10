import { loadQmlJs, eq, done } from "./qmljs.mjs";
const F = loadQmlJs("../Helpers/Fmt.js");

eq("spark low/mid/high", F.spark([0, 50, 100]), "▁▅█");
eq("spark clamps", F.spark([-5, 140]), "▁█");
eq("spark empty", F.spark([]), "");
// Eighth-block precision: each 5% volume step changes a 10-cell meter (so 35, 40 and 45% look different).
eq("meter 62% of 10", F.meter(0.62, 10), { on: "██████▎", off: "░░░" });
eq("meter 35%", F.meter(0.35, 10), { on: "███▌", off: "░░░░░░" });
eq("meter 40%", F.meter(0.4, 10), { on: "████", off: "░░░░░░" });
eq("meter 45%", F.meter(0.45, 10), { on: "████▌", off: "░░░░░" });
for (let v = 0; v < 100; v += 5)
  if (JSON.stringify(F.meter(v / 100, 10)) === JSON.stringify(F.meter((v + 5) / 100, 10)))
    eq(`meter ${v}% vs ${v + 5}% differ`, true, false);
eq("meter clamps above 1", F.meter(1.3, 10), { on: "██████████", off: "" });
eq("meter clamps below 0", F.meter(-1, 4), { on: "", off: "░░░░" });
eq("elide short", F.elide("kitty", 10), "kitty");
eq("elide long", F.elide("a".repeat(12), 10), "aaaaaaaaa…");
eq("elide null", F.elide(null, 10), "");
eq("ago seconds", F.ago(42), "just now");
eq("ago minutes", F.ago(3 * 60 + 59), "3 min ago");
eq("ago hours", F.ago(5 * 3600), "5 h ago");
eq("ago days", F.ago(7 * 86400 + 5), "7 d ago");
eq("ago future", F.ago(-30), "just now");
eq("mmss", F.mmss(83.9), "1:23");
eq("mmss hour", F.mmss(3725), "62:05");
eq("mmss negative", F.mmss(-4), "0:00");
eq("clock", F.clock(new Date(2026, 11, 7, 9, 5)), "mon 07 09:05");
eq("clock 12h morning", F.clock(new Date(2026, 11, 7, 9, 5), true), "mon 07 9:05am");
eq("clock 12h noon", F.clock(new Date(2026, 11, 7, 12, 30), true), "mon 07 12:30pm");
eq("clock 12h midnight", F.clock(new Date(2026, 11, 7, 0, 1), true), "mon 07 12:01am");
// Calendar: ISO weeks, Monday first, always 6 rows.
eq("isoWeek mid-year", F.isoWeek(new Date(2026, 11, 7)), 50);
eq("isoWeek jan 1 2027 is week 53 of 2026", F.isoWeek(new Date(2027, 0, 1)), 53);
eq("isoWeek dec 29 2025 is week 1", F.isoWeek(new Date(2025, 11, 29)), 1);
const g = F.monthGrid(2026, 11);
eq("grid rows", g.length, 6);
eq("grid first row week", g[0].week, 49);
eq("grid first cell is mon nov 30", [g[0].days[0].d, g[0].days[0].off], [30, -1]);
eq("grid dec 1 is tue", [g[0].days[1].d, g[0].days[1].off], [1, 0]);
eq("grid last cell", [g[5].days[6].d, g[5].days[6].off], [10, 1]);
eq("grid feb 2027 starts monday", [F.monthGrid(2027, 1)[0].days[0].d, F.monthGrid(2027, 1)[0].days[0].off], [1, 0]);
eq("monthName", F.monthName(2026, 11), "december 2026");
eq("dayOfYear", F.dayOfYear(new Date(2026, 11, 7)), 341);
// Copy times: "today 14:32 · 3 min ago" (now and t in local time).
{
  const now = new Date(2026, 11, 8, 14, 35, 0).getTime();
  const at = (d, h, m) => new Date(2026, 11, d, h, m, 0).getTime() / 1000;
  eq("when just now", F.when(at(8, 14, 35), now), "today 14:35 · just now");
  eq("when minutes", F.when(at(8, 14, 32), now), "today 14:32 · 3 min ago");
  eq("when hours", F.when(at(8, 9, 5), now), "today 09:05 · 5 h ago");
  eq("when yesterday", F.when(at(7, 22, 0), now), "yesterday 22:00 · 16 h ago");
  eq("when older", F.when(at(1, 8, 0), now), "tue 1 dec 08:00 · 7 d ago");
}

done("fmt.test");
