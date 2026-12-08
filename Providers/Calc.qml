import QtQuick
import Quickshell
import qs.Services
import "../Helpers/CalcParse.js" as CalcParse

// Inline answers in run mode: maths, units, currency, dates (qalc), world clocks, crypto and stocks.
// Answers arrive asynchronously; `answered` asks the launcher to refresh. Enter copies the answer.
Scope {
  id: root
  signal answered()
  property var pending: null  // network lookup waiting for typing to pause

  // One answer per request: "100 usd" fans out to Settings.currencies, "10 km" to miles.
  function query(q: string): var {
    if (!q) return [];
    return CalcParse.parseAll(q, new Date(), Settings.currencies).reduce((out, req) => out.concat(root.one(q, req)), []);
  }

  function one(q: string, req): var {
    req.query = q;
    const key = JSON.stringify(req);
    const hit = calc.peek(key);
    if (hit !== undefined) return hit ? [root.item(hit, req)] : [];
    if (req.kind === "qalc" || req.kind === "time") {
      calc.resolve(req, key, () => root.answered());
      return [];
    }
    // "$A", "$AA", "$AAP" must not each fetch.
    if (root.pending?.key !== key) { root.pending = { req, key }; lookup.restart(); }
    return [root.item({ title: `fetching ${req.symbol ?? req.place}…`, sub: q, copy: "", failed: true }, req)];
  }

  function item(r, req): var {
    const copy = () => { if (!r.failed) Quickshell.execDetached(["wl-copy", "--", String(r.copy)]); };
    const paste = () => { if (!r.failed) Paste.text(String(r.copy)); };
    const glyph = req.kind === "time" ? "◷" : req.kind === "qalc" ? "=" : "$";
    return {
      id: "calc:" + req.query + ":" + (req.expr ?? ""), section: "calc", kind: req.kind === "qalc" ? "calc" : req.kind,
      icon: "", glyph, image: "", title: r.title, sub: r.sub,
      preview: { title: r.title, sub: r.failed ? r.sub : "↵ pastes the answer · ⇧↵ copies it",
                 text: req.expr ? req.expr.replace(" to -", " to ") : req.query },
      run: paste,
      actions: r.failed ? [] : [{ id: "calc:paste", title: "paste", key: "↵", run: paste }, { id: "calc:copy", title: "copy", key: "⇧↵", run: copy }],
    };
  }

  function stop(): void { root.pending = null; calc.stop(); }
  Calculator { id: calc }
  Timer {
    id: lookup
    interval: 350
    onTriggered: {
      const p = root.pending;
      root.pending = null;
      if (p) calc.resolve(p.req, p.key, () => root.answered());
    }
  }
}
