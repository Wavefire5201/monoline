.pragma library

// Link cards for the clipboard preview: decide whether a copied URL is safe to fetch, and pull
// title/description/image/site/favicon out of the page's HTML. Pure JS (no QML), so node can test it.

// A single http(s) URL and nothing else, or null
function singleUrl(text) {
  var t = String(text || "").trim();
  if (!t || t.length > 2048 || /\s/.test(t)) return null;
  return /^https?:\/\/[^/\s?#]+/i.test(t) ? t : null;
}

// Query parameters and path words that usually mean a one-time or secret link: fetching it in the
// background could use up a password reset or sign someone in, so those are never previewed.
var SECRET_PARAMS =
  /^(token|access_token|id_token|refresh_token|code|auth|authorization|key|api_?key|sig|signature|secret|password|pass|pwd|otp|session|sessionid|sid|ticket|nonce|state|magic|reset|verify|verification|confirm|invite|hash|jwt|x-amz-signature|x-amz-credential|x-goog-signature|expires)$/i;
var SECRET_PATH =
  /\/(reset|reset-password|password|verify|verification|confirm|magic|magic-link|invite|invitation|activate|unsubscribe|oauth|oauth2|authorize|login|signin|sign-in|logout|callback|auth)(\/|$)/i;

function hostOf(url) {
  var m = String(url).match(/^https?:\/\/(?:[^@/]*@)?(\[[^\]]+\]|[^:/?#]+)/i);
  return m ? m[1].toLowerCase() : "";
}

function isPrivateHost(host) {
  if (
    !host ||
    host === "localhost" ||
    /\.(local|lan|home|internal|localdomain|home\.arpa)$/.test(host) ||
    host.indexOf(".") === -1
  )
    return true;
  if (/^\[/.test(host)) return true; // IPv6 literals: skip rather than classify
  var m = host.match(/^(\d+)\.(\d+)\.(\d+)\.(\d+)$/);
  if (!m)
    // Other numeric spellings ("127.1", "0x7f.0.0.1") also reach IPs; the fetcher resolves and checks
    // every host anyway, this just lets the preview say why up front
    return host.split(".").every(function (label) {
      return /^(0x[0-9a-f]+|\d+)$/i.test(label);
    });
  var a = +m[1],
    b = +m[2];
  return (
    a === 10 ||
    a === 127 ||
    a === 0 ||
    (a === 172 && b >= 16 && b <= 31) ||
    (a === 192 && b === 168) ||
    (a === 169 && b === 254) ||
    (a === 100 && b >= 64 && b <= 127)
  );
}

// Why this URL shouldn't be fetched ("private", "secret"), or "" when it's fine
function skipReason(url) {
  var host = hostOf(url);
  if (isPrivateHost(host)) return "private";
  if (/^https?:\/\/[^/]*@/i.test(url)) return "secret"; // credentials in the URL
  var rest = url.replace(/^https?:\/\/[^/?#]+/i, "");
  var path = rest.split(/[?#]/)[0];
  if (SECRET_PATH.test(path)) return "secret";
  var query = (rest.split("?")[1] || "").split("#")[0];
  var fragment = rest.split("#")[1] || "";
  var params = (query + "&" + fragment).split("&");
  for (var i = 0; i < params.length; i++) {
    var name = decodeURIComponentSafe(params[i].split("=")[0]);
    if (name && SECRET_PARAMS.test(name)) return "secret";
  }
  // A long random-looking segment (mixed letters and digits, 32+ chars) is usually a token
  var segs = path.split("/");
  for (var j = 0; j < segs.length; j++) {
    var s = segs[j];
    if (
      s.length >= 32 &&
      /^[A-Za-z0-9_\-.=]+$/.test(s) &&
      /\d/.test(s) &&
      /[A-Za-z]/.test(s) &&
      !/^[0-9a-f-]{36}$/i.test(s)
    )
      return "secret";
  }
  return "";
}

function decodeURIComponentSafe(s) {
  try {
    return decodeURIComponent(s);
  } catch (e) {
    return s;
  }
}

function decodeEntities(s) {
  return String(s)
    .replace(/&(#x?[0-9a-f]+|amp|lt|gt|quot|apos|nbsp|#39);/gi, function (whole, code) {
      var c = code.toLowerCase();
      if (c === "amp") return "&";
      if (c === "lt") return "<";
      if (c === "gt") return ">";
      if (c === "quot") return '"';
      if (c === "apos" || c === "#39") return "'";
      if (c === "nbsp") return " ";
      var n = c.charAt(1) === "x" ? parseInt(c.slice(2), 16) : parseInt(c.slice(1), 10);
      return Number.isNaN(n) ? whole : String.fromCodePoint(n);
    })
    .replace(/\s+/g, " ")
    .trim();
}

function attr(tag, name) {
  var m = tag.match(new RegExp("\\s" + name + "\\s*=\\s*(\"([^\"]*)\"|'([^']*)'|([^\\s>]+))", "i"));
  return m ? (m[2] !== undefined ? m[2] : m[3] !== undefined ? m[3] : m[4]) : null;
}

// Resolve href against the page URL (no URL class in QML's JS engine)
function resolveUrl(base, href) {
  if (!href) return "";
  href = href.trim();
  if (/^https?:\/\//i.test(href)) return href;
  if (/^(data|javascript|mailto):/i.test(href)) return "";
  var origin = (base.match(/^https?:\/\/[^/?#]+/i) || [""])[0];
  if (href.indexOf("//") === 0) return base.split(":")[0] + ":" + href;
  if (href.charAt(0) === "/") return origin + href;
  var dir = base.split(/[?#]/)[0];
  dir = dir.slice(0, dir.lastIndexOf("/") + 1) || origin + "/";
  return dir + href;
}

// { title, description, siteName, image, favicon } from the page HTML (fields may be "")
function parseHtml(html, pageUrl) {
  var head = String(html || "");
  var end = head.search(/<\/head>/i);
  if (end > 0) head = head.slice(0, end);
  var meta = {};
  var tags = head.match(/<meta\b[^>]*>/gi) || [];
  for (var i = 0; i < tags.length; i++) {
    var key = (attr(tags[i], "property") || attr(tags[i], "name") || "").toLowerCase();
    var content = attr(tags[i], "content");
    if (key && content !== null && meta[key] === undefined) meta[key] = decodeEntities(content);
  }
  var titleTag = head.match(/<title[^>]*>([\s\S]*?)<\/title>/i);
  var icon = "";
  var links = head.match(/<link\b[^>]*>/gi) || [];
  for (var j = 0; j < links.length; j++) {
    var rel = (attr(links[j], "rel") || "").toLowerCase();
    if (/(^|\s)(icon|shortcut icon|apple-touch-icon)(\s|$)/.test(rel)) {
      icon = attr(links[j], "href") || "";
      if (/apple-touch-icon/.test(rel)) break; // larger, prefer it
    }
  }
  var origin = (pageUrl.match(/^https?:\/\/[^/?#]+/i) || [""])[0];
  return {
    title: meta["og:title"] || meta["twitter:title"] || (titleTag ? decodeEntities(titleTag[1]) : ""),
    description: meta["og:description"] || meta["twitter:description"] || meta.description || "",
    siteName: meta["og:site_name"] || meta["application-name"] || hostOf(pageUrl).replace(/^www\./, ""),
    image: resolveUrl(
      pageUrl,
      meta["og:image:secure_url"] ||
        meta["og:image"] ||
        meta["og:image:url"] ||
        meta["twitter:image"] ||
        meta["twitter:image:src"] ||
        "",
    ),
    favicon: icon ? resolveUrl(pageUrl, decodeEntities(icon)) : origin + "/favicon.ico",
  };
}
