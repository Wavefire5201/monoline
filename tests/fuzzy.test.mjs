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
gt("title match beats subtitle match", Z.best("term", ["Terminal", ""]), Z.best("term", ["Kitty", "terminal emulator"]));
eq("best null when nothing matches", Z.best("zzz", ["Kitty", "terminal"]), null);
// lowered=true skips lowercasing for haystacks the caller already lowercased.
eq("pre-lowered haystack scores the same", Z.best("spo", ["spotify", "music"], true), Z.best("spo", ["Spotify", "Music"]));
done("fuzzy.test");
