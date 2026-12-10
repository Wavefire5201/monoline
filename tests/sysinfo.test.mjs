import { loadQmlJs, eq, done } from "./qmljs.mjs";
const S = loadQmlJs("../Helpers/SysInfo.js");

eq("loadavg", S.load("2.14 2.16 2.12 3/7413 752724\n"), [2.14, 2.16, 2.12]);
eq("loadavg junk", S.load(""), [0, 0, 0]);

const mi =
  "MemTotal:       32000000 kB\nMemFree: 1 kB\nMemAvailable:   20000000 kB\nSwapTotal:      16000000 kB\nSwapFree:        4000000 kB\n";
eq("memory and swap in bytes", S.mem(mi), {
  total: 32768000000,
  used: 12288000000,
  swapTotal: 16384000000,
  swapUsed: 12288000000,
});

const nd = `Inter-|   Receive                                                |  Transmit
 face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
    lo: 130285120619 1 0 0 0 0 0 0 130285120619 1 0 0 0 0 0 0
  eno1: 228770315609 2 0 0 0 0 0 0 632122605869 3 0 0 0 0 0 0
 wlan0: 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0
`;
eq("net counters for one interface", S.net(nd, "eno1"), { rx: 228770315609, tx: 632122605869 });
eq("net: missing interface", S.net(nd, "nope"), null);
eq("rate from two samples", S.rate({ rx: 1000, tx: 500, t: 0 }, { rx: 3000, tx: 1500, t: 2000 }), {
  rx: 1000,
  tx: 500,
});
eq("rate never negative (counter reset)", S.rate({ rx: 5000, tx: 5000, t: 0 }, { rx: 10, tx: 10, t: 1000 }), {
  rx: 0,
  tx: 0,
});

eq("default route interface", S.defaultIface("default via 192.168.0.1 dev eno1 proto static metric 100\n"), "eno1");
eq("no default route", S.defaultIface(""), "");

const df = `Filesystem     Type        1B-blocks          Used        Avail Mounted on
/dev/nvme2n1p2 ext4     983353782272  886984945664  46345080832 /
/dev/nvme2n1p2 ext4     983353782272  886984945664  46345080832 /home/x/bind
/dev/nvme1n1p1 fuseblk 2048405794816 1764500930560 283904864256 /media/2TB SSD
/dev/sdb1      ext4    7937302376448 7862610911232  57001000000 /mnt/8TB2
/dev/nvme0n1p1 vfat        100663296      38896640     61766656 /boot/efi
`;
eq(
  "disks: one per device, spaces in mount kept, /boot skipped",
  S.disks(df).map(d => d.mount),
  ["/", "/media/2TB SSD", "/mnt/8TB2"],
);
// avail comes from df, not size - used: ext4's reserved blocks are not free to you.
eq("disk sizes", S.disks(df)[0], { mount: "/", size: 983353782272, used: 886984945664, avail: 46345080832 });
eq("bytes: GiB like df -h", S.bytes(886984945664), "826 G");
eq("bytes: TiB", S.bytes(7937302376448), "7.2 T");
eq("bytes: small", S.bytes(512), "512 B");
eq("bytes: KiB", S.bytes(80000), "78 K");
eq("bytes: MB one decimal under 10", S.bytes(1234567), "1.2 M");
eq("uptime", S.uptime("531339.04 10804639.63\n"), "6d 3h");
eq("uptime short", S.uptime("3700.5 1\n"), "1h 1m");
done("sysinfo.test");
