import { loadQmlJs, eq, done } from "./qmljs.mjs";
const F = loadQmlJs("../Helpers/Fmt.js");

eq("spark low/mid/high", F.spark([0, 50, 100]), "▁▅█");
eq("spark clamps", F.spark([-5, 140]), "▁█");
eq("spark empty", F.spark([]), "");
eq("meter 62% of 10", F.meter(0.62, 10), { on: "██████", off: "░░░░" });
eq("meter clamps above 1", F.meter(1.3, 10), { on: "██████████", off: "" });
eq("meter clamps below 0", F.meter(-1, 4), { on: "", off: "░░░░" });
eq("elide short", F.elide("kitty", 10), "kitty");
eq("elide long", F.elide("a".repeat(12), 10), "aaaaaaaaa…");
eq("elide null", F.elide(null, 10), "");
eq("pct", F.pct(0.416), "42%");
eq("clock", F.clock(new Date(2026, 11, 7, 9, 5)), "mon 07 09:05");
done("fmt.test");
