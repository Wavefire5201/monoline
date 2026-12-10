pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../Helpers/LinkMeta.js" as LinkMeta

// Link cards: page title, description, site, OG image and favicon for a
// copied URL. Fetches go through scripts/link-fetch.py, which resolves every host and redirect hop,
// refuses non-public addresses and pins the checked IP for curl. Callers check LinkMeta.skipReason()
// first: one-time/secret links are never fetched. Images land in <cacheDir>/link-previews/, pruned
// after two weeks.
//
//   LinkPreview.request(url)   start a fetch (no-op when cached or in flight)
//   LinkPreview.get(url)       {title, description, siteName, imagePath, faviconPath, url, failed} or null;
//                              re-read when `revision` changes
Singleton {
  id: root

  property int revision: 0
  property var entries: ({})
  property var inflight: ({})
  readonly property string dir: Settings.cacheDir + "/link-previews/"
  readonly property string fetcher: Qt.resolvedUrl("../scripts/link-fetch.py").toString().replace("file://", "")

  function get(url: string): var { return root.entries[url] ?? null; }

  // At most `parallel` page fetches at once; the rest wait in `queue`.
  readonly property int parallel: 3
  property var queue: []
  property int running: 0

  function request(url: string): void {
    if (!url || root.entries[url] || root.inflight[url]) return;
    root.inflight[url] = true;
    root.queue.push(url);
    root.pump();
  }

  function pump(): void {
    while (root.running < root.parallel && root.queue.length) {
      root.running++;
      pageFetch.createObject(root, { url: root.queue.shift() }).running = true;
    }
  }

  function store(url: string, meta: var): void {
    const e = Object.assign({}, root.entries);
    e[url] = meta;
    const keys = Object.keys(e);
    if (keys.length > 300) for (const k of keys.slice(0, 100)) delete e[k];
    root.entries = e;
    delete root.inflight[url];
    root.revision++;
  }

  function cacheImage(url: string, src: string, field: string, maxBytes: int): void {
    if (!src) return;
    imageFetch.createObject(root, { url, src, field, maxBytes, path: root.dir + Qt.md5(src) + ".img" }).running = true;
  }

  Component {
    id: pageFetch
    Process {
      id: pf
      property string url
      command: ["python3", "-I", root.fetcher, "page", url]
      stdout: StdioCollector { id: out }
      onExited: {
        let res = null;
        try { res = JSON.parse(out.text); } catch (e) {}
        if (!res || !res.ok) {
          root.store(pf.url, { failed: true, reason: res?.reason ?? "error", url: pf.url });
          root.running--; root.pump();
          pf.destroy();
          return;
        }
        const finalUrl = res.url || pf.url;
        let meta;
        if (String(res.type).toLowerCase().startsWith("image/")) {
          meta = { title: decodeURIComponent(finalUrl.split(/[?#]/)[0].split("/").pop() || ""), description: "",
                   siteName: LinkMeta.hostOf(finalUrl).replace(/^www\./, ""), image: finalUrl, favicon: "" };
        } else {
          meta = LinkMeta.parseHtml(res.body, finalUrl);
        }
        meta.url = finalUrl;
        meta.failed = !meta.title && !meta.image;
        root.store(pf.url, meta);
        if (!meta.failed) {
          root.cacheImage(pf.url, meta.image, "imagePath", 8000000);
          root.cacheImage(pf.url, meta.favicon, "faviconPath", 1000000);
        }
        root.running--; root.pump();
        pf.destroy();
      }
    }
  }

  Component {
    id: imageFetch
    Process {
      id: imf
      property string url
      property string src
      property string path
      property string field
      property int maxBytes
      // Qt can't tell an SVG by its content alone (the cache name ends in .img): rasterize those.
      command: ["sh", "-c", 'python3 -I "$1" image "$2" "$3" "$4" >/dev/null || exit 1; if head -c 1024 "$3" | grep -qi "<svg"; then rsvg-convert -w 128 -h 128 -a -o "$3.png" "$3" && mv "$3.png" "$3"; fi',
                "sh", root.fetcher, src, path, String(maxBytes)]
      onExited: code => {
        const meta = root.entries[imf.url];
        if (code === 0 && meta) {
          const e = Object.assign({}, root.entries);
          e[imf.url] = Object.assign({}, meta, { [imf.field]: "file://" + imf.path });
          root.entries = e;
          root.revision++;
        }
        imf.destroy();
      }
    }
  }

  // Cache dir, and drop files older than two weeks.
  Process {
    running: true
    command: ["sh", "-c", "mkdir -p \"$1\" && find \"$1\" -type f -mtime +14 -delete", "sh", root.dir]
  }
}
