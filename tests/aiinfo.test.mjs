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

done("aiinfo.test");
