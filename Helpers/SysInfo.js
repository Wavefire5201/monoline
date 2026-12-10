.pragma library

// Parsers for the bar's system overview (/proc, df, ip route). All sizes in bytes.

function load(text) {
  const f = String(text ?? "")
    .trim()
    .split(/\s+/)
    .slice(0, 3)
    .map(Number);
  return f.length === 3 && f.every(n => !Number.isNaN(n)) ? f : [0, 0, 0];
}

function mem(text) {
  const get = k => 1024 * Number((String(text).match(new RegExp(`^${k}:\\s+(\\d+)`, "m")) || [0, 0])[1]);
  const total = get("MemTotal"),
    swapTotal = get("SwapTotal");
  return { total, used: total - get("MemAvailable"), swapTotal, swapUsed: swapTotal - get("SwapFree") };
}

// Receive and transmit byte counters of one interface from /proc/net/dev.
function net(text, iface) {
  for (const line of String(text).split("\n")) {
    const i = line.indexOf(":");
    if (i < 0 || line.slice(0, i).trim() !== iface) continue;
    const f = line
      .slice(i + 1)
      .trim()
      .split(/\s+/)
      .map(Number);
    return { rx: f[0], tx: f[8] };
  }
  return null;
}

// Bytes per second between two {rx, tx, t(ms)} samples.
function rate(a, b) {
  const dt = (b.t - a.t) / 1000;
  if (!(dt > 0)) return { rx: 0, tx: 0 };
  return { rx: Math.max(0, (b.rx - a.rx) / dt), tx: Math.max(0, (b.tx - a.tx) / dt) };
}

function defaultIface(text) {
  const m = String(text).match(/^default .*?\bdev (\S+)/m);
  return m ? m[1] : "";
}

// `df -B1 --output=source,fstype,size,used,target`: one row per device (bind mounts repeat it), without
// /boot and /efi partitions.
function disks(text) {
  const seen = new Set(),
    out = [];
  for (const line of String(text).split("\n").slice(1)) {
    const m = line.match(/^(\S+)\s+(\S+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(.+)$/);
    if (!m || seen.has(m[1])) continue;
    const mount = m[6].trim();
    if (/^\/(boot|efi)(\/|$)/.test(mount)) continue;
    seen.add(m[1]);
    // avail, not size - used: ext4 keeps ~5% for root, which no program of yours can fill.
    out.push({ mount, size: Number(m[3]), used: Number(m[4]), avail: Number(m[5]) });
  }
  return out;
}

// "826 G", "7.2 T", "1.2 M": one decimal under 10, binary units like df -h and free -h.
function bytes(n) {
  const u = ["B", "K", "M", "G", "T", "P"];
  let i = 0;
  while (n >= 1000 && i < u.length - 1) {
    n /= 1024;
    i++;
  }
  return `${i > 0 && n < 10 ? n.toFixed(1) : Math.round(n)} ${u[i]}`;
}

function uptime(text) {
  const s = Number(String(text).trim().split(/\s+/)[0]) || 0;
  const d = Math.floor(s / 86400),
    h = Math.floor((s % 86400) / 3600),
    m = Math.floor((s % 3600) / 60);
  return d > 0 ? `${d}d ${h}h` : `${h}h ${m}m`;
}
