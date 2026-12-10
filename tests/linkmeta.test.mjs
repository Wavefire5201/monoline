// Which copied URLs get a link card, and what the card shows.
import { loadQmlJs, eq, done } from "./qmljs.mjs";
const L = loadQmlJs("../Helpers/LinkMeta.js");
const check = eq;

check("single url", L.singleUrl("  https://github.com/x/y  "), "https://github.com/x/y");
check("not a url", L.singleUrl("see https://a.com"), null);
check("ftp", L.singleUrl("ftp://a.com/x"), null);
for (const [u, want] of [
  ["https://github.com/anomalyco/hex", ""],
  ["https://www.google.com/travel/flights/s/ZT3Qsms7Ev8aWcVP9", ""],
  ["https://en.wikipedia.org/wiki/Monado", ""],
  ["https://example.com/reset-password?token=abc123", "secret"],
  ["https://accounts.example.com/magic/link", "secret"],
  ["https://app.x.com/auth/callback?code=4/0Ab", "secret"],
  ["https://s3.amazonaws.com/b/k?X-Amz-Signature=deadbeef", "secret"],
  ["https://x.com/i/verify/abcdef0123456789abcdef0123456789abcd", "secret"],
  ["https://cdn.x.com/f/aZ3kP9qL2mN8vB4xC7tR1wY6uE5oI0sD", "secret"],
  ["https://x.com/item/550e8400-e29b-41d4-a716-446655440000", ""],
  ["http://127.0.0.1:8790/google/login", "private"],
  ["http://192.168.1.20:8080/", "private"],
  ["http://nas:8080/", "private"],
  ["https://nas.local/share", "private"],
  ["https://user:pw@example.com/", "secret"],
  ["http://127.1:8080/", "private"],
  ["http://0x7f.0.0.1/", "private"],
  ["http://2130706433/", "private"],
  ["https://deadbeef.cafe/", ""],
  ["https://1.1.1.1/", ""],
])
  check(`skip ${u}`, L.skipReason(u), want);

const html = `<html><head><title>Fallback &amp; Title</title>
<meta property="og:title" content="Hex &#8212; voice dictation">
<meta name="description" content="Plain description">
<meta property='og:description' content='Hold a key, speak, and it pastes.'>
<meta property="og:image" content="/img/card.png">
<meta property="og:site_name" content="GitHub">
<link rel="shortcut icon" href="//github.githubassets.com/favicon.ico">
</head><body><meta property="og:title" content="ignored body tag"></body></html>`;
check("parse og", L.parseHtml(html, "https://github.com/anomalyco/hex"), {
  title: "Hex — voice dictation",
  description: "Hold a key, speak, and it pastes.",
  siteName: "GitHub",
  image: "https://github.com/img/card.png",
  favicon: "https://github.githubassets.com/favicon.ico",
});
check("parse bare", L.parseHtml("<title>Just a title</title>", "https://www.example.org/a/b?c=d"), {
  title: "Just a title",
  description: "",
  siteName: "example.org",
  image: "",
  favicon: "https://www.example.org/favicon.ico",
});
check("relative", L.resolveUrl("https://a.com/x/y.html?q=1", "img/z.png"), "https://a.com/x/img/z.png");

done("linkmeta.test");
