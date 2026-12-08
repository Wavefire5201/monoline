import QtQuick
import Quickshell
import Quickshell.Io
import "../Helpers/CalcParse.js" as CalcParse

// Answers requests parsed by Helpers/CalcParse.js (ported from noctalia-v4's CalculatorService):
//  qalc    one `qalc -f -` started on the first maths query (~0.5 s), then ~1 ms per answer
//  time    `date` with TZ from `timedatectl list-timezones`
//  crypto  CoinGecko simple price, stock: Yahoo Finance chart meta (no keys; one minute cache)
// Not a singleton: one per launcher. qalc runs only while the launcher is shown (stop() on close).
// Results: {title, sub, copy, failed?} or null when there is nothing worth showing.
Scope {
  id: root
  property var cache: ({})     // key -> {value, expires}
  property var inflight: ({})  // key -> [callbacks]
  property var queue: []       // qalc queries waiting for their sentinel: [{id, expr, lines, cb}]
  property int nextId: 0
  property var zones: []
  readonly property int priceTtl: 60000
  readonly property int shortTtl: 15000

  function peek(key: string): var {
    const hit = root.cache[key];
    return hit && (hit.expires === 0 || hit.expires > Date.now()) ? hit.value : undefined;
  }

  // cb(result) runs once the answer (or null) is cached under key.
  function resolve(req, key: string, cb): void {
    if (root.peek(key) !== undefined) return cb(root.peek(key));
    if (root.inflight[key]) return void root.inflight[key].push(cb);
    root.inflight[key] = [cb];
    const done = (value, ttl) => {
      root.cache[key] = { value, expires: ttl ? Date.now() + ttl : 0 };
      const cbs = root.inflight[key] ?? [];
      delete root.inflight[key];
      cbs.forEach(f => f(value));
    };
    switch (req.kind) {
    case "qalc": return root.resolveQalc(req, done);
    case "time": return root.resolveTime(req, done);
    case "crypto": return root.resolveCrypto(req, done);
    case "stock": return root.resolveStock(req, done);
    default: done(null, 0);
    }
  }

  // ---- qalc

  function resolveQalc(req, done): void {
    // Clock- and rate-dependent answers expire quickly.
    const volatile = /\b(now|today|tomorrow|yesterday)\b|[a-z]{3}\s+to\s+-?[a-z]{3}$/i.test(req.expr);
    root.evaluate(req.expr, result => {
      if (result === null || !CalcParse.acceptQalc(req.query, req.expr, result))
        return done(null, volatile ? root.shortTtl : 0);
      const shown = CalcParse.tidyResult(result);
      done({ title: shown, sub: req.query, copy: CalcParse.copyValue(shown) }, volatile ? root.shortTtl : 0);
    });
  }

  function evaluate(expr: string, cb): void {
    const id = root.nextId++;
    root.queue.push({ id, expr, lines: [], cb });
    if (!qalc.running) qalc.running = true;
    else root.send(root.queue[root.queue.length - 1]);
  }

  // Each query is followed by a sentinel that qalc echoes, so multi-line answers can't shift later ones.
  function send(q): void { qalc.write(q.expr.replace(/[\r\n]/g, " ") + `\n"@@hl${q.id}"\n`); }

  function onLine(line: string): void {
    const head = root.queue[0];
    if (!head) return;
    if (line === `"@@hl${head.id}"`) {
      root.queue.shift();
      head.cb(head.lines.find(l => !/^(error|warning):/i.test(l)) ?? null);
    } else if (line.trim()) {
      head.lines.push(line.trim());
    }
  }

  function stop(): void { qalc.running = false; }

  Process {
    id: qalc
    command: ["qalc", "-t", "-s", "color 0", "-f", "-"]
    stdinEnabled: true
    stdout: SplitParser { onRead: line => root.onLine(line) }
    onStarted: root.queue.forEach(q => root.send(q))
    onExited: {
      const q = root.queue;
      root.queue = [];
      q.forEach(x => x.cb(null));
    }
  }

  // ---- time zones

  readonly property var aliases: ({
    nyc: "America/New_York", "new york city": "America/New_York", la: "America/Los_Angeles",
    sf: "America/Los_Angeles", "san francisco": "America/Los_Angeles", seattle: "America/Los_Angeles",
    austin: "America/Chicago", dallas: "America/Chicago", houston: "America/Chicago",
    boston: "America/New_York", miami: "America/New_York", uk: "Europe/London", england: "Europe/London",
    japan: "Asia/Tokyo", china: "Asia/Shanghai", beijing: "Asia/Shanghai", india: "Asia/Kolkata",
    mumbai: "Asia/Kolkata", delhi: "Asia/Kolkata", korea: "Asia/Seoul", germany: "Europe/Berlin",
    france: "Europe/Paris", spain: "Europe/Madrid", italy: "Europe/Rome", australia: "Australia/Sydney",
    "hong kong": "Asia/Hong_Kong", taiwan: "Asia/Taipei", utc: "UTC", gmt: "UTC",
  })

  function findZone(place: string): string {
    const p = place.toLowerCase().trim();
    if (root.aliases[p]) return root.aliases[p];
    const want = p.replace(/\s+/g, "_");
    const city = z => z.toLowerCase().split("/").pop();
    return root.zones.find(z => city(z) === want) ?? root.zones.find(z => city(z).startsWith(want)) ?? "";
  }

  function resolveTime(req, done): void {
    const go = () => {
      const zone = root.findZone(req.place);
      if (!zone) return done(null, root.shortTtl);
      timeProc.createObject(root, { zone, done }).running = true;
    };
    if (root.zones.length) go();
    else { zoneList.pending.push(go); zoneList.running = true; }
  }

  Process {
    id: zoneList
    property var pending: []
    command: ["timedatectl", "list-timezones"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.zones = text.split("\n").filter(Boolean);
        const p = zoneList.pending;
        zoneList.pending = [];
        p.forEach(f => f());
      }
    }
  }

  Component {
    id: timeProc
    Process {
      id: tp
      property string zone
      property var done
      environment: ({ TZ: zone })
      command: ["date", "+%a %-I:%M %p|%:z|%a %b %-d"]
      stdout: StdioCollector { id: tpOut }
      onExited: {
        const p = tpOut.text.trim().split("|");
        tp.done(p.length === 3 ? { title: p[0], copy: p[0], sub: `${tp.zone.replace(/_/g, " ")} · UTC${p[1]} · ${p[2]}` } : null, root.shortTtl);
        tp.destroy();
      }
    }
  }

  // ---- crypto and stocks

  function resolveCrypto(req, done): void {
    const vs = (req.reverse ? req.from : req.to).toLowerCase();
    root.getJson(`https://api.coingecko.com/api/v3/simple/price?ids=${encodeURIComponent(req.coin)}&vs_currencies=${vs}&include_24hr_change=true`, data => {
      const price = data?.[req.coin]?.[vs];
      if (typeof price !== "number") return done(root.failed(req.symbol, "api.coingecko.com"), root.shortTtl);
      if (req.reverse) {
        const coins = req.amount / price;
        return done({ title: `${root.num(coins, 8)} ${req.symbol}`, copy: String(+coins.toPrecision(10)),
                      sub: `${root.num(req.amount, 2)} ${req.from} at ${root.money(price, req.from)} per ${req.symbol}` }, root.priceTtl);
      }
      const value = req.amount * price;
      done({ title: root.money(value, req.to), copy: String(+value.toFixed(value >= 1 ? 2 : 8)),
             sub: `${root.num(req.amount, 8)} ${req.symbol} ${root.change(data[req.coin][vs + "_24h_change"])}`.trim() }, root.priceTtl);
    });
  }

  function resolveStock(req, done): void {
    root.getJson(`https://query1.finance.yahoo.com/v8/finance/chart/${encodeURIComponent(req.symbol)}?range=1d&interval=1d`, data => {
      const meta = data?.chart?.result?.[0]?.meta;
      if (typeof meta?.regularMarketPrice !== "number")
        return done(data?.chart?.error ? null : root.failed(req.symbol, "query1.finance.yahoo.com"), root.shortTtl);
      const prev = meta.chartPreviousClose || meta.previousClose;
      const pct = prev ? (meta.regularMarketPrice - prev) / prev * 100 : undefined;
      done({ title: `${root.money(meta.regularMarketPrice, meta.currency || "USD")}  ${root.change(pct)}`.trim(),
             copy: String(meta.regularMarketPrice),
             sub: [meta.symbol || req.symbol, meta.longName || meta.shortName, meta.fullExchangeName].filter(Boolean).join(" · ") }, root.priceTtl);
    });
  }

  function failed(what: string, host: string): var {
    return { title: `couldn't load ${what}`, sub: host, copy: "", failed: true };
  }

  function getJson(url: string, cb): void {
    const xhr = new XMLHttpRequest();
    let finished = false;
    const finish = d => { if (!finished) { finished = true; cb(d); } };
    xhr.onreadystatechange = () => {
      if (xhr.readyState !== XMLHttpRequest.DONE) return;
      let body = null;
      try { body = JSON.parse(xhr.responseText); } catch (e) {}
      finish(xhr.status === 200 || xhr.status === 404 ? body : null);
    };
    xhr.open("GET", url);
    xhr.timeout = 6000;
    xhr.ontimeout = () => finish(null);
    xhr.send();
  }

  readonly property var symbols: ({ USD: "$", EUR: "€", GBP: "£", JPY: "¥", CNY: "¥", INR: "₹", KRW: "₩", CAD: "CA$", AUD: "A$" })
  function num(n: real, maxDecimals: int): string {
    const a = Math.abs(n);
    const s = Number(n).toLocaleString(Qt.locale("en_US"), "f", a >= 1000 ? 2 : a >= 1 ? Math.min(4, maxDecimals) : maxDecimals);
    return s.includes(".") ? s.replace(/0+$/, "").replace(/\.$/, "") : s;
  }
  function money(n: real, cur: string): string {
    const code = String(cur || "USD").toUpperCase();
    const s = Number(n).toLocaleString(Qt.locale("en_US"), "f", Math.abs(n) >= 1 ? 2 : 6);
    return root.symbols[code] ? root.symbols[code] + s : `${s} ${code}`;
  }
  function change(pct): string {
    return typeof pct === "number" && !isNaN(pct) ? (pct >= 0 ? "+" : "−") + Math.abs(pct).toFixed(2) + "%" : "";
  }
}
