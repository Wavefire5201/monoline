import { loadQmlJs, eq, done } from "./qmljs.mjs";
const M = loadQmlJs("../Helpers/Markup.js");

// Summaries are plain text (freedesktop spec): everything is escaped.
eq("escape &", M.escapeHtml("Tom & Jerry"), "Tom &amp; Jerry");
eq("escape tags", M.escapeHtml("a < b <b>x</b>"), "a &lt; b &lt;b&gt;x&lt;/b&gt;");
eq("escape quotes", M.escapeHtml(`say "hi"`), "say &quot;hi&quot;");
eq("escape null", M.escapeHtml(null), "");

// Bodies keep b/i/u/br and http(s) links; everything else is stripped or escaped.
eq("keep basic", M.body("<b>bold</b> <i>it</i> <u>u</u><br>x"), "<b>bold</b> <i>it</i> <u>u</u><br>x");
eq("drop img", M.body(`see <img src="http://evil/x.png"> this`), "see  this");
eq("drop unknown tag keep text", M.body("<span style='x'>hi</span>"), "hi");
eq(
  "keep https link",
  M.body(`<a href="https://example.com/a?b=1&c=2">link</a>`),
  `<a href="https://example.com/a?b=1&amp;c=2">link</a>`,
);
eq("drop file link", M.body(`<a href="file:///etc/passwd">x</a>`), "x");
eq("drop js link", M.body(`<a href='javascript:alert(1)'>x</a>`), "x");
eq("stray lt", M.body("1 < 2 & 3 > 2"), "1 &lt; 2 &amp; 3 &gt; 2");
eq("entities kept", M.body("a &amp; b &lt;c&gt;"), "a &amp; b &lt;c&gt;");
eq("attrs on b dropped", M.body(`<b onclick="x">b</b>`), "<b>b</b>");
eq("unclosed tag", M.body("<b>bold"), "<b>bold");
eq("newlines", M.body("a\nb"), "a<br>b");
done("markup.test");
