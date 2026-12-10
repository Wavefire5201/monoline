import { loadQmlJs, eq, done } from "./qmljs.mjs";
const Z = loadQmlJs("../Helpers/Fuzzy.js");
const gt = (name, a, b) => eq(name, a !== null && (b === null || a > b), true);

gt("prefix beats a non-match", Z.score("spo", "Spotify"), Z.score("spo", "Signal Desktop"));
eq("no match is null", Z.score("xyz", "Spotify"), null);
eq("empty query matches everything with 0", Z.score("", "Spotify"), 0);
eq("case-insensitive", Z.score("SPO", "spotify") === Z.score("spo", "Spotify"), true);
gt("prefix beats word start", Z.score("fire", "Firefox"), Z.score("fox", "Firefox Nightly"));
gt("word start beats mid-word", Z.score("code", "VS Code"), Z.score("code", "Barcode Scanner"));
gt("mid-word substring beats subsequence", Z.score("ode", "Barcode"), Z.score("ode", "Obsidian Desktop"));
gt("acronym beats scattered subsequence", Z.score("gc", "Google Chrome"), Z.score("gc", "Magic"));
eq("subsequence still matches", Z.score("ktty", "kitty") !== null, true);
gt("shorter text wins a tie", Z.score("ki", "kitty"), Z.score("ki", "kitty terminal"));
eq("order matters", Z.score("yttik", "kitty"), null);

// best(): highest score over several fields, title weighted over the rest.
gt(
  "title match beats subtitle match",
  Z.best("term", ["Terminal", ""]),
  Z.best("term", ["Kitty", "terminal emulator"]),
);
eq("best null when nothing matches", Z.best("zzz", ["Kitty", "terminal"]), null);
// lowered=true skips lowercasing for haystacks the caller already lowercased.
eq(
  "pre-lowered haystack scores the same",
  Z.best("spo", ["spotify", "music"], true),
  Z.best("spo", ["Spotify", "Music"]),
);
// prep()/scoreP()/bestP(): the same scores from a haystack prepared once (lowercase, word-start
// letters, letter mask), so a keystroke only compares.
{
  const texts = [
    "Spotify",
    "Signal Desktop",
    "Google Chrome",
    "Magic",
    "VS Code",
    "Barcode Scanner",
    "kitty",
    "kitty terminal",
    "Obsidian Desktop",
    "Firefox Nightly",
    "café-noir_2024",
    "Ünïcode Ëmoji",
    "a",
    "",
    "https://example.com/a/really/long/path?q=42",
    "foo.bar-baz qux",
    "x".repeat(700) + " gc",
  ];
  const queries = [
    "",
    "s",
    "spo",
    "gc",
    "code",
    "ode",
    "ki",
    "ktty",
    "fn",
    "café",
    "ü",
    "42",
    "x",
    "zz",
    "a b",
    "com/a",
  ];
  let same = true;
  for (const t of texts)
    for (const q of queries) {
      const a = Z.score(q, t),
        b = Z.scoreP(q.toLowerCase(), Z.prep(t));
      if (a !== b) {
        same = false;
        console.log(`  differs: q=${JSON.stringify(q)} t=${JSON.stringify(t.slice(0, 30))}: ${a} vs ${b}`);
      }
    }
  eq("scoreP(prep) equals score for every pair", same, true);
  eq(
    "bestP equals best",
    Z.bestP("term", ["Kitty", "terminal emulator"].map(Z.prep)),
    Z.best("term", ["Kitty", "terminal emulator"]),
  );
  eq("bestP null when nothing matches", Z.bestP("zzz", ["Kitty", "terminal"].map(Z.prep)), null);
  eq("prep of null is empty", Z.scoreP("a", Z.prep(null)), null);
}
// narrow(): the candidates for a query are the hits of its longest searched prefix, so typing on and
// backspacing both rescore only what can still match; a new data generation starts over.
{
  const all = ["a", "b"],
    n = Z.narrow();
  eq("first search uses everything", Z.pool(n, "fi", all, 0), all);
  Z.keep(n, "fi", ["fi-hits"]);
  eq("typing on uses the prefix's hits", Z.pool(n, "fir", all, 0), ["fi-hits"]);
  Z.keep(n, "fir", ["fir-hits"]);
  Z.keep(n, "fire", ["fire-hits"]);
  eq("backspace reuses the shorter query's hits", Z.pool(n, "fir", all, 0), ["fir-hits"]);
  eq("a different query starts over", Z.pool(n, "kit", all, 0), all);
  Z.keep(n, "fi", ["fi-hits"]);
  eq("new data generation starts over", Z.pool(n, "fir", all, 1), all);
  eq("empty query uses everything", Z.pool(n, "", all, 1), all);
}
done("fuzzy.test");
