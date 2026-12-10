import { loadQmlJs, eq, done } from "./qmljs.mjs";
const A = loadQmlJs("../Helpers/AiInfo.js");

eq(
  "claude: header, then one row per limit",
  A.parse("Claude\nSession  12%  ·  2h 10m  ·  ▲ 3 pts\nWeekly   40%  ·  3d 4h  ·  ▼ 5 pts\nOpus 4.7  7%  ·  5d"),
  {
    title: "Claude",
    rows: [
      { label: "Session", pct: 12, rest: ["2h 10m", "▲ 3 pts"] },
      { label: "Weekly", pct: 40, rest: ["3d 4h", "▼ 5 pts"] },
      { label: "Opus 4.7", pct: 7, rest: ["5d"] },
    ],
    notes: [],
  },
);
eq("empty pace and reset parts are dropped", A.parse("Codex · power\nSession  0%  ·    ·  ").rows, [
  { label: "Session", pct: 0, rest: [] },
]);
eq(
  "a line without a percentage is a note",
  A.parse("OpenCode Go (stale)\nlast fetch failed\nRolling   86%  ·  1h").notes,
  ["last fetch failed"],
);
eq("an error tooltip has no rows", A.parse("token expired"), { title: "token expired", rows: [], notes: [] });
eq("nothing", A.parse(""), { title: "", rows: [], notes: [] });

eq("brief: reset and pace", A.brief(["2d 9h", "▼58"]), { reset: "2d 9h", pace: "▼58", extra: [] });
eq("brief: pace words and arrows dropped", A.brief(["5h 00m", "on track"]), { reset: "5h 00m", pace: "", extra: [] });
eq("brief: spaced pace points", A.brief(["2h 10m", "▲ 3 pts"]), { reset: "2h 10m", pace: "▲3", extra: [] });
eq(
  "brief: reset inside a pace part, extra percentages kept",
  A.brief(["→", "on track", "wk 93%↑", "▲56 (resets 4d 8h)"]),
  {
    reset: "4d 8h",
    pace: "▲56",
    extra: ["wk 93%↑"],
  },
);
eq("brief: resets now", A.brief(["↓", "▼100", "wk 0%↓", "▼100 (resets now)"]), {
  reset: "now",
  pace: "▼100",
  extra: ["wk 0%↓"],
});
eq("brief: nothing", A.brief([]), { reset: "", pace: "", extra: [] });

done("aiinfo.test");
