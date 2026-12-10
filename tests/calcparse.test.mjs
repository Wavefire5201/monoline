// Parse typical launcher input, run the qalc
// expressions through a real `qalc -f -`, and apply acceptQalc.
import { execFileSync } from "node:child_process";
import { loadQmlJs, done } from "./qmljs.mjs";
const P = loadQmlJs("../Helpers/CalcParse.js");

// qalc's "today" is the real date, so date answers are computed from it.
const now = new Date();
const day0 = new Date(now.getFullYear(), now.getMonth(), now.getDate());
const dayMs = 86400000;
const nextXmas =
  new Date(now.getFullYear(), 11, 25) < day0
    ? new Date(now.getFullYear() + 1, 11, 25)
    : new Date(now.getFullYear(), 11, 25);
const iso = d =>
  `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
const untilXmas = String(Math.round((nextXmas - day0) / dayMs));
const since2026 = String(Math.round((day0 - new Date(2026, 0, 1)) / dayMs));
const plus90 = iso(new Date(day0.getFullYear(), day0.getMonth(), day0.getDate() + 90));
const cases = [
  // [input, expected kind or null, optional expected answer substring]
  ["5 km to miles", "qalc", "3.106855961 mi"],
  ["5 ft in cm", "qalc", "152.4 cm"],
  ["1 in to cm", "qalc", "2.54 cm"],
  ["72f to c", "qalc", "22.22222222 °C"],
  ["100 c in f", "qalc", "212 °F"],
  ["-40 celsius to fahrenheit", "qalc", "°F"],
  ["15% of 340", "qalc", "51"],
  ["340 + 15%", "qalc", "391"],
  ["3 x 4", "qalc", "12"],
  ["log(1000)", "qalc", "3"],
  ["sqrt(2) * pi", "qalc", "4.442882938"],
  ["100 usd to eur", "qalc", "€"],
  ["1 GiB in MB", "qalc", "1073.741824 MB"],
  ["255 to hex", "qalc", "0xFF"],
  ["80 mph to kph", "qalc", "km/h"],
  ["days until dec 25", "qalc", untilXmas],
  ["days until christmas", "qalc", untilXmas],
  ["days since 2026-01-01", "qalc", since2026],
  ["today + 90 days", "qalc", plus90],
  ["2^64", "qalc", "1.844674407E19"],
  ["= 5 + 3", "qalc", "8"],
  ["1 btc", "crypto"],
  ["2.5 eth to eur", "crypto"],
  ["sol price", "crypto"],
  ["100 usd to btc", "crypto"],
  ["$AAPL", "stock"],
  ["nvda stock", "stock"],
  ["time in tokyo", "time"],
  // currency: pairs without an amount, no "to", names and symbols
  ["usd to yen", "qalc", "¥"],
  ["usd in jpy", "qalc", "¥"],
  ["100 usd jpy", "qalc", "¥"],
  ["100 dollars in yen", "qalc", "¥"],
  ["5000 yen to usd", "qalc", "$"],
  ["50 eur to gbp", "qalc", ""],
  ["100000 won to usd", "qalc", "$"],
  // data units are case-folded (qalc reads "gb" as gram·barn), squared units written as m2
  ["1 gb to mib", "qalc", "953.6743164 MiB"],
  ["1 acre to m2", "qalc", "4046.856422 m²"],
  // must stay out of app search
  ["firefox", null],
  ["7zip", null],
  ["2048", null],
  ["steam", null],
  ["code", null],
  ["5 +", null],
  ["foo bar 2 baz", "qalc", "REJECT"],
];

const qalcExprs = [];
const rows = cases.map(([input, kind, want]) => {
  const r = P.parse(input, now);
  if (r && r.kind === "qalc") qalcExprs.push(r.expr);
  return { input, kind, want, r };
});
const sentinel = i => `"@@END${i}"`;
const out = execFileSync("qalc", ["-t", "-s", "color 0", "-f", "-"], {
  input: qalcExprs.map((e, i) => e + "\n" + sentinel(i)).join("\n") + "\n",
}).toString();
const answers = {};
let buf = [],
  idx = 0;
for (const line of out.split("\n")) {
  if (line === sentinel(idx)) {
    answers[qalcExprs[idx]] = buf.join(" | ");
    buf = [];
    idx++;
  } else if (line.trim()) buf.push(line.trim());
}

let fail = 0;
for (const [raw, want] of [
  ["22.22222222 °C", "22.222222 °C"],
  ["€91.2659", "€91.27"],
  ["3.106855961 mi", "3.106856 mi"],
  ["1.844674407E19", "1.844674407E19"],
  ["0xFF", "0xFF"],
  ["51", "51"],
  ["−40 °F", "−40 °F"],
  ["$30122.93", "$30122.93"],
  ["0.3333333333", "0.333333"],
  ["128.74752 km/h", "128.74752 km/h"],
  ["¥159.5418", "¥159.54"],
]) {
  const got = P.tidyResult(raw);
  const ok = got === want;
  if (!ok) fail++;
  console.log(`${ok ? "ok  " : "FAIL"} tidy ${raw.padEnd(21)} -> ${got}`);
}
for (const { input, kind, want, r } of rows) {
  const gotKind = r ? r.kind : null;
  let ok = gotKind === kind,
    detail = r ? JSON.stringify(r) : "null";
  if (ok && gotKind === "qalc") {
    const ans = answers[r.expr];
    const accepted = P.acceptQalc(input, r.expr, ans);
    detail = `${r.expr}  =>  ${ans}${accepted ? "" : "  (rejected)"}`;
    ok = want === "REJECT" ? !accepted : accepted && ans.includes(want);
  }
  if (!ok) fail++;
  console.log(`${ok ? "ok  " : "FAIL"} ${input.padEnd(26)} ${detail}`);
}
// parseAll: a bare amount with a currency or unit fans out to the usual targets (Raycast-style).
{
  const T = ["USD", "EUR", "JPY", "GBP"];
  const exprs = q => (P.parseAll ? P.parseAll(q, now, T) : []).map(r => r.expr);
  const check = (name, got, want) => {
    const ok = JSON.stringify(got) === JSON.stringify(want);
    if (!ok) fail++;
    console.log(
      `${ok ? "ok  " : "FAIL"} ${name}${ok ? "" : `: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`,
    );
  };
  check("100 usd fans out to the other currencies", exprs("100 usd"), [
    "100 USD to -EUR",
    "100 USD to -JPY",
    "100 USD to -GBP",
  ]);
  check("¥5000 fans out from JPY", exprs("¥5000"), ["5000 JPY to -USD", "5000 JPY to -EUR", "5000 JPY to -GBP"]);
  check("100 dollars", exprs("100 dollars")[0], "100 USD to -EUR");
  check("10 km to miles", exprs("10 km"), ["10 km to -mi"]);
  check("70 kg to pounds", exprs("70 kg"), ["70 kg to -lb"]);
  check("6 ft to metres", exprs("6 ft"), ["6 ft to -m"]);
  check("a full query stays one answer", exprs("5 km to miles"), ["5 km to -miles"]);
  check("non-maths stays empty", exprs("firefox"), []);
  check("plain maths stays one", exprs("3 x 4"), ["3 × 4"]);
}
{
  const ok = P.tidyResult("CNY 666.5716") === "CNY 666.57";
  if (!ok) fail++;
  console.log(`${ok ? "ok  " : "FAIL"} money with an ISO code rounds to cents: ${P.tidyResult("CNY 666.5716")}`);
}
if (fail) {
  console.log(`calcparse.test: ${fail} failed`);
  process.exit(1);
}
done("calcparse.test");
