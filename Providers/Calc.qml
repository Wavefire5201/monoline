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

  function query(q: string): var {
    const req = q ? CalcParse.parse(q) : null;
    if (!req) return [];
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
    const glyph = req.kind === "time" ? "◷" : req.kind === "qalc" ? "=" : "$";
    return {
      id: "calc:" + req.query, section: "calc", kind: req.kind === "qalc" ? "calc" : req.kind,
      icon: "", glyph, image: "", title: r.title, sub: r.sub,
      preview: { title: r.title, sub: r.failed ? r.sub : "↵ copies the answer", text: req.query },
      run: copy, actions: r.failed ? [] : [{ id: "calc:copy", title: "copy", run: copy }],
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
