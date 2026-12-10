.pragma library

// Turns what someone types in the launcher into one calculator request:
//   { kind: "qalc", expr }                       evaluate with qalculate
//   { kind: "crypto", coin, amount, to }         <amount> <coin> [to <fiat>]
//   { kind: "crypto", coin, amount, from, reverse: true }   <amount> <fiat> to <coin>
//   { kind: "stock", symbol }                    $AAPL, aapl stock, stock aapl
//   { kind: "time", place }                      time in tokyo
// or null when the text doesn't look like a calculation (so app search stays clean).
// Pure JS with no QML dependencies, so it can be unit-tested with node.

var COINS = {
  btc: "bitcoin",
  bitcoin: "bitcoin",
  eth: "ethereum",
  ether: "ethereum",
  ethereum: "ethereum",
  sol: "solana",
  solana: "solana",
  xrp: "ripple",
  ripple: "ripple",
  doge: "dogecoin",
  dogecoin: "dogecoin",
  ada: "cardano",
  cardano: "cardano",
  bnb: "binancecoin",
  ltc: "litecoin",
  litecoin: "litecoin",
  dot: "polkadot",
  polkadot: "polkadot",
  trx: "tron",
  tron: "tron",
  avax: "avalanche-2",
  avalanche: "avalanche-2",
  link: "chainlink",
  chainlink: "chainlink",
  pol: "polygon-ecosystem-token",
  matic: "polygon-ecosystem-token",
  xmr: "monero",
  monero: "monero",
  ton: "the-open-network",
  shib: "shiba-inu",
  usdt: "tether",
  tether: "tether",
  usdc: "usd-coin",
  sui: "sui",
  pepe: "pepe",
};

// Targets that mean "show in this base/format", where qalc's "-" (no mixed units) prefix doesn't belong
var FORMAT_TARGETS = [
  "hex",
  "hexadecimal",
  "dec",
  "decimal",
  "bin",
  "binary",
  "oct",
  "octal",
  "roman",
  "base",
  "optimal",
  "fraction",
  "mixed",
  "utc",
  "sci",
  "scientific",
  "time",
  "duo",
  "duodecimal",
  "sexa",
  "bijective",
  "fp32",
  "fp64",
  "unicode",
  "partial",
  "factors",
  "prefix",
];

var MONTH_NAMES = [
  "january",
  "february",
  "march",
  "april",
  "may",
  "june",
  "july",
  "august",
  "september",
  "october",
  "november",
  "december",
];

// "dec", "december", "sept" -> 12/12/9; any word that's a 3+ letter prefix of a month name
function monthNumber(word) {
  var w = String(word).toLowerCase();
  if (w.length < 3) return 0;
  for (var i = 0; i < 12; i++) {
    if (MONTH_NAMES[i].indexOf(w) === 0) return i + 1;
  }
  return 0;
}

var NUM = "-?\\d[\\d,]*(?:\\.\\d+)?|-?\\.\\d+";

function coinId(word) {
  return COINS[String(word).toLowerCase()] || null;
}

// Currencies by ISO code, common name and symbol ("pound" stays a weight; say gbp or quid).
var CURRENCY_CODES = [
  "usd",
  "eur",
  "jpy",
  "gbp",
  "cny",
  "krw",
  "inr",
  "cad",
  "aud",
  "chf",
  "hkd",
  "twd",
  "sgd",
  "mxn",
  "brl",
  "sek",
  "nok",
  "dkk",
  "nzd",
  "thb",
  "php",
  "idr",
  "vnd",
  "myr",
  "pln",
  "czk",
  "huf",
  "zar",
  "ils",
  "aed",
  "sar",
];
var CURRENCY_NAMES = {
  dollar: "USD",
  dollars: "USD",
  buck: "USD",
  bucks: "USD",
  euro: "EUR",
  euros: "EUR",
  yen: "JPY",
  yuan: "CNY",
  rmb: "CNY",
  renminbi: "CNY",
  won: "KRW",
  rupee: "INR",
  rupees: "INR",
  peso: "MXN",
  pesos: "MXN",
  franc: "CHF",
  francs: "CHF",
  baht: "THB",
  ringgit: "MYR",
  rand: "ZAR",
  sterling: "GBP",
  quid: "GBP",
};
var CURRENCY_SYMBOLS = { $: "USD", "€": "EUR", "£": "GBP", "¥": "JPY", "₩": "KRW", "₹": "INR" };
var SYM = "[$€£¥₩₹]";

function currency(word) {
  if (!word) return null;
  var w = String(word).toLowerCase();
  if (CURRENCY_CODES.indexOf(w) >= 0) return w.toUpperCase();
  return CURRENCY_NAMES[w] || CURRENCY_SYMBOLS[w] || null;
}

// The other system's unit for a bare quantity ("10 km" -> mi). Temperatures go through tempUnit.
var UNIT_PAIRS = {
  km: "mi",
  mi: "km",
  mile: "km",
  miles: "km",
  m: "ft",
  ft: "m",
  feet: "m",
  foot: "m",
  cm: "in",
  mm: "in",
  inch: "cm",
  inches: "cm",
  kg: "lb",
  lb: "kg",
  lbs: "kg",
  g: "oz",
  oz: "g",
  l: "gal",
  gal: "l",
  mph: "km/h",
  kmh: "mph",
  kph: "mph",
  "km/h": "mph",
  yd: "m",
  st: "kg",
};

function num(s) {
  return parseFloat(String(s).replace(/,/g, ""));
}

function pad(n) {
  return (n < 10 ? "0" : "") + n;
}

// "dec 25", "december 25", "25 dec", "12/25", "2026-12-25" -> ISO date; next occurrence when no year
function isoDate(text, now) {
  var t = text
    .trim()
    .toLowerCase()
    .replace(/(\d)(st|nd|rd|th)\b/g, "$1");
  var m;
  if ((m = t.match(/^(\d{4})-(\d{1,2})-(\d{1,2})$/))) return m[1] + "-" + pad(+m[2]) + "-" + pad(+m[3]);
  var md; // [month, day, year]; year 0 = the next one
  if ((m = t.match(/^([a-z]+)\.?\s+(\d{1,2})(?:,?\s+(\d{4}))?$/)) && monthNumber(m[1]))
    md = [monthNumber(m[1]), +m[2], +(m[3] || 0)];
  else if ((m = t.match(/^(\d{1,2})\s+([a-z]+)\.?(?:,?\s+(\d{4}))?$/)) && monthNumber(m[2]))
    md = [monthNumber(m[2]), +m[1], +(m[3] || 0)];
  else if ((m = t.match(/^(\d{1,2})\/(\d{1,2})(?:\/(\d{4}))?$/))) md = [+m[1], +m[2], +(m[3] || 0)];
  else if (t === "christmas") md = [12, 25, 0];
  else if (t === "new year" || t === "new years" || t === "new year's") md = [1, 1, 0];
  else return null;
  var month = md[0],
    day = md[1],
    year = md[2];
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  if (!year) {
    year = now.getFullYear();
    var candidate = new Date(year, month - 1, day);
    var today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    if (candidate < today) year += 1;
  }
  return year + "-" + pad(month) + "-" + pad(day);
}

function tempUnit(word) {
  var w = word.toLowerCase().replace(/^°/, "");
  if (w === "f" || w === "fahrenheit" || w === "degf") return "°F";
  if (w === "c" || w === "celsius" || w === "centigrade" || w === "degc") return "°C";
  if (w === "k" || w === "kelvin") return "K";
  return null;
}

function parse(query, now) {
  now = now || new Date();
  var q = String(query || "")
    .trim()
    .replace(/\s+/g, " ");
  if (!q || q.length > 200) return null;
  q = q.replace(/^(what is|what's|calc|calculate|=)\s*/i, "").replace(/\s*[=?]$/, "");
  if (!q) return null;
  var m;

  // Stocks: $AAPL, aapl stock, stock aapl
  if (
    (m = q.match(/^\$([a-z][a-z0-9.\-^]{0,9})$/i)) ||
    (m = q.match(/^([a-z][a-z0-9.\-^]{0,9}) stock$/i)) ||
    (m = q.match(/^stock ([a-z][a-z0-9.\-^]{0,9})$/i))
  )
    return { kind: "stock", symbol: m[1].toUpperCase() };

  // Time zones: time in tokyo, now in new york
  if ((m = q.match(/^(?:time|now|clock)\s+in\s+([a-z][a-z .'\-_/]{1,40})$/i)))
    return { kind: "time", place: m[1].trim() };

  // Crypto: [amount] coin [to|in fiat], coin price, amount fiat to coin
  if ((m = q.match(/^([a-z]+) price$/i)) && coinId(m[1]))
    return { kind: "crypto", coin: coinId(m[1]), symbol: m[1].toUpperCase(), amount: 1, to: "USD" };
  if (
    (m = q.match(new RegExp("^(" + NUM + ")?\\s*([a-z]+)(?:\\s+(?:to|in|->)\\s+([a-z]{3}))?$", "i"))) &&
    coinId(m[2]) &&
    (m[1] || m[3])
  ) {
    return {
      kind: "crypto",
      coin: coinId(m[2]),
      symbol: m[2].toUpperCase(),
      amount: m[1] ? num(m[1]) : 1,
      to: (m[3] || "USD").toUpperCase(),
    };
  }
  if (
    (m = q.match(new RegExp("^(" + NUM + ")\\s*([a-z]{3})\\s+(?:to|in|->)\\s+([a-z]+)$", "i"))) &&
    coinId(m[3]) &&
    !coinId(m[2])
  )
    return {
      kind: "crypto",
      coin: coinId(m[3]),
      symbol: m[3].toUpperCase(),
      amount: num(m[1]),
      from: m[2].toUpperCase(),
      reverse: true,
    };

  // Currency pairs: "usd to yen", "100 usd jpy", "$100 in eur", "5000 yen to usd" (amount defaults to 1).
  if (
    (m = q.match(
      new RegExp(
        "^(?:(" + SYM + ")\\s*)?(" + NUM + ")?\\s*([a-z]+)?\\s+(?:(?:to|in|into|->)\\s+)?([a-z]+|" + SYM + ")$",
        "i",
      ),
    ))
  ) {
    var from = m[1] ? currency(m[1]) : currency(m[3]);
    var to = currency(m[4]);
    if (from && to && from !== to && !(m[1] && m[3]))
      return { kind: "qalc", expr: (m[2] ? num(m[2]) : 1) + " " + from + " to -" + to };
  }

  // Date distance: days until dec 25, days since 2026-01-01
  if ((m = q.match(/^(days|weeks)\s+(until|till|to|since|from)\s+(.+)$/i))) {
    var date = isoDate(m[3], now);
    if (!date) return null;
    var since = /^(since|from)$/i.test(m[2]);
    var expr = since ? 'days("' + date + '"; today)' : 'days(today; "' + date + '")';
    if (m[1].toLowerCase() === "weeks") expr = "(" + expr + ") / 7";
    return { kind: "qalc", expr: expr };
  }

  // Everything else goes to qalc, but only if it looks like maths (keeps "firefox" out)
  var dateWords = /^(now|today|tomorrow|yesterday)\b/i.test(q);
  if (!/\d/.test(q) && !dateWords && !/^(pi|e|sqrt|ln|log|sin|cos|tan)\b/i.test(q)) return null;
  // A bare number or a lone word with digits (e.g. "7zip", "2048") isn't a calculation
  if (/^[\d,.]+$/.test(q) || /^[a-z]+\d+[a-z\d]*$/i.test(q) || (/^\d+[a-z]+$/i.test(q) && !/^\d+(k|m|b)$/i.test(q)))
    return null;
  if (/[+\-*/^×÷(]\s*$/.test(q)) return null; // still typing

  var e = q;
  // Temperatures: "72f to c", "100 c in f", "-40 celsius to fahrenheit"
  if (
    (m = e.match(new RegExp("^(" + NUM + ")\\s*(°?[a-z]+)\\s+(?:to|in|->)\\s+(°?[a-z]+)$", "i"))) &&
    tempUnit(m[2]) &&
    tempUnit(m[3])
  )
    return { kind: "qalc", expr: num(m[1]) + " " + tempUnit(m[2]) + " to " + tempUnit(m[3]) };
  // Percentages: "15% of 80"
  e = e.replace(/(\d)\s*%\s+of\s+/gi, "$1% × ");
  // "3 x 4" -> 3 × 4 (qalc reads x as a variable)
  e = e.replace(/(\d)\s*x\s*(?=[\d.(])/gi, "$1 × ");
  // Data sizes: qalc reads "gb" as gram·barn, so write them the way it expects ("1 gb to mib" -> GB, MiB)
  e = e.replace(/\b([kmgtp])(i?)b\b/gi, function (_w, p, i) {
    return p.toUpperCase() + (i ? "i" : "") + "B";
  });
  // Squared and cubed units: "m2" -> m^2
  e = e.replace(/\b(km|cm|mm|m|ft|in|mi|yd)([23])\b/g, "$1^$2");
  // log means log10, as in Raycast/Google
  e = e.replace(/\blog\s*\(/gi, "log10(");
  // "5 ft in cm" -> "5 ft to cm" (but keep "1 in to cm", where "in" is inches)
  if (!/\s(to|->)\s/i.test(e) && (m = e.match(/^(.*\d.*?)\s+in\s+(°?[a-z$€£¥][\w°$€£¥/]*)$/i)))
    e = m[1] + " to " + m[2];
  // Plain single-unit targets: ask qalc not to answer in mixed units ("3 mi + 188 yd")
  if (
    (m = e.match(/^(.*\S)\s+(to|->)\s+([a-z°$€£¥][\w°$€£¥/]*)$/i)) &&
    FORMAT_TARGETS.indexOf(m[3].toLowerCase()) === -1
  )
    e = m[1] + " to -" + m[3];

  return { kind: "qalc", expr: e };
}

// Every answer to show for a query: a bare amount with a currency fans out to `targets` (ISO codes, the
// source left out); a bare quantity with a unit converts to the other system ("10 km" -> mi).
// Anything else is parse() as one request, or none.
function parseAll(query, now, targets) {
  var q = String(query || "")
      .trim()
      .replace(/\s+/g, " "),
    m;
  if ((m = q.match(new RegExp("^(?:(" + SYM + ")\\s*)?(" + NUM + ")\\s*([a-z]+|" + SYM + ")?$", "i")))) {
    var from = m[1] ? currency(m[1]) : currency(m[3]);
    if (from && !(m[1] && m[3])) {
      var n = num(m[2]);
      return (targets || [])
        .filter(function (t) {
          return t !== from;
        })
        .map(function (t) {
          return { kind: "qalc", expr: n + " " + from + " to -" + t };
        });
    }
  }
  if ((m = q.match(new RegExp("^(" + NUM + ")\\s*(°?[a-z]+(?:/h)?)$", "i")))) {
    var u = m[2].toLowerCase(),
      t = tempUnit(m[2]);
    if (t && (m[2].charAt(0) === "°" || u.length > 1))
      return [{ kind: "qalc", expr: num(m[1]) + " " + t + " to " + (t === "°C" ? "°F" : "°C") }];
    if (UNIT_PAIRS[u]) return [{ kind: "qalc", expr: num(m[1]) + " " + m[2] + " to -" + UNIT_PAIRS[u] }];
  }
  var r = parse(query, now);
  return r ? [r] : [];
}

// Decide whether a qalc answer is worth showing for this input
function acceptQalc(input, expr, result) {
  var r = String(result || "").trim();
  if (!r || /^(error|warning)/i.test(r)) return false;
  // Unevaluated echo (e.g. "1 / 0", unknown words)
  if (r.replace(/\s/g, "") === expr.replace(/\s/g, "")) return false;
  // Words read as a product of obscure units ("foo bar" -> "6.4E-35 z J·m·bits²")
  if (/[·²³]/.test(r) && !/[·²³^*]/.test(input + " " + expr)) return false;
  // A quoted string only makes sense for date/time questions
  if (/^".*"$/.test(r) && !/\b(now|today|tomorrow|yesterday|utc|\d{4}-\d{2})/i.test(input)) return false;
  return true;
}

// What gets copied: plain ASCII minus, no surrounding quotes (qalc never groups digits)
function copyValue(result) {
  return String(result)
    .replace(/−/g, "-")
    .replace(/^"(.*)"$/, "$1");
}

// Shorten qalc's 10-digit answers for display: money to 2 decimals, anything else to at most 6
// ("22.22222222 °C" -> "22.222222 °C", "€91.2659" -> "€91.27"); exponents and hex are left alone.
function tidyResult(result) {
  var r = String(result);
  var money = /^[−-]?([$€£¥₹₩]|[A-Z]{3} )/.test(r);
  return r.replace(/(\d+)\.(\d+)(?![\dE])/g, function (whole, intPart, frac, offset) {
    if (r.charAt(offset + whole.length) === "E") return whole;
    var decimals = money ? 2 : 6;
    if (!money && frac.length <= decimals) return whole;
    var fixed = Number(intPart + "." + frac).toFixed(decimals);
    return money ? fixed : fixed.replace(/0+$/, "").replace(/\.$/, "");
  });
}
