import { execFileSync } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { done, eq, loadQmlJs } from "./qmljs.mjs";

const C = loadQmlJs("../Helpers/ClipQuery.js");

eq("plain terms", C.parse("Foo  bar"), { terms: ["foo", "bar"], text: "foo bar", kind: "", app: "" });
eq("filters", C.parse("type:im app:Kit x"), { terms: ["x"], text: "x", kind: "image", app: "kit" });
eq("half-typed filter is ignored", C.parse("type: app:"), { terms: [], text: "", kind: "", app: "" });
eq("unknown type is a term", C.parse("type:zz"), { terms: ["type:zz"], text: "type:zz", kind: "", app: "" });
eq("subseq escapes LIKE", C.subseq("a%_"), "%a%\\%%\\_%");
eq("quote doubles quotes", C.quote("it's"), "'it''s'");
eq("matches kind and app", C.matches(C.parse("type:link app:fire"), { kind: "link", app: "Firefox" }), true);
eq("matches wrong kind", C.matches(C.parse("type:link"), { kind: "text", app: "" }), false);
eq("size", [C.size(512), C.size(12 * 1024), C.size(3.2 * 1024 * 1024)], ["512 B", "12 KiB", "3 MiB"]);
eq("filtered", [C.filtered(C.parse("x")), C.filtered(C.parse("app:a"))], [false, true]);

// The SQL against a real history built by scripts/clip-db.
const T = mkdtempSync(join(tmpdir(), "clipquery-"));
const env = { ...process.env, MONOLINE_STATE_DIR: T, MONOLINE_CONFIG_DIR: T, PATH: `${process.env.PATH}` };
const root = new URL("..", import.meta.url).pathname;
const store = s => execFileSync("python3", ["-I", `${root}scripts/clip-db`, "store"], { input: s, env });
store(`${"padding ".repeat(200)}the needle is deep in here`);
store("https://example.com/it's");
store("50% off_today");
store("unrelated");
const run = sql => JSON.parse(execFileSync("sqlite3", ["-json", join(T, "clipboard.db"), sql]).toString() || "[]");
const previews = q => run(C.search(C.parse(q), 50)).map(r => r.kind);
eq(
  "recent has total",
  run(C.recent(2)).map(r => r.total),
  [4, 4],
);
eq("deep match past the preview", run(C.search(C.parse("ndl dep"), 10)).length, 1);
eq("quote in a term", previews("it's"), ["link"]);
eq("type filter", previews("type:link"), ["link"]);
eq("percent and underscore are literal", run(C.search(C.parse("0%o_t"), 10)).length, 1);
eq("no match", previews("zzzz"), []);
rmSync(T, { recursive: true });

done("clipquery.test");
