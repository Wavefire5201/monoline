.pragma library

// Notification text for Text.StyledText. Summaries are plain text (freedesktop spec), so they are
// escaped. Bodies may use the spec's markup: keep <b> <i> <u> <br> and <a href> to http(s) only;
// every other tag (notably <img>, which StyledText would fetch) is dropped, keeping its text.

function escapeHtml(s) {
  return String(s ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

var ENTITY = /^&(#\d+|#x[0-9a-f]+|amp|lt|gt|quot|apos|nbsp);$/i;
var TOKEN = /<(\/?)([a-z][a-z0-9]*)\b([^>]*)>|&#?[a-z0-9]+;|[<>&\n]/gi;

function attr(attrs, name) {
  var m = attrs.match(new RegExp("\\b" + name + "\\s*=\\s*(\"([^\"]*)\"|'([^']*)'|([^\\s>]+))", "i"));
  return m ? (m[2] !== undefined ? m[2] : m[3] !== undefined ? m[3] : m[4]) : null;
}

function body(s) {
  var text = String(s ?? ""),
    out = "",
    last = 0,
    links = [],
    m;
  TOKEN.lastIndex = 0;
  while ((m = TOKEN.exec(text)) !== null) {
    out += text.slice(last, m.index);
    last = TOKEN.lastIndex;
    var tok = m[0];
    if (m[2] === undefined) {
      // entity, stray character or newline
      out += tok === "\n" ? "<br>" : ENTITY.test(tok) ? tok : escapeHtml(tok);
      continue;
    }
    var closing = m[1] === "/",
      tag = m[2].toLowerCase();
    if (tag === "b" || tag === "i" || tag === "u") out += "<" + (closing ? "/" : "") + tag + ">";
    else if (tag === "br" && !closing) out += "<br>";
    else if (tag === "a") {
      if (closing) {
        if (links.pop()) out += "</a>";
        continue;
      }
      var href = attr(m[3], "href") || "";
      var ok = /^https?:\/\/[^\s"<>]+$/i.test(href);
      links.push(ok);
      if (ok)
        out += '<a href="' + href.replace(/&(?!(#\d+|#x[0-9a-f]+|[a-z]+);)/gi, "&amp;").replace(/"/g, "&quot;") + '">';
    }
  }
  return out + text.slice(last);
}
