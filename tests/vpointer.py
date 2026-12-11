#!/usr/bin/env python3
"""A virtual pointer for the nested test compositor (zwlr_virtual_pointer_v1), with no dependencies.

    vpointer.py move X Y
    vpointer.py click X Y [right]
    vpointer.py drag X1 Y1 X2 Y2 [STEPS]
    vpointer.py hover X1 Y1 X2 Y2 [STEPS]   move without a button held, in steps
    vpointer.py dblclick X Y
    vpointer.py scroll X Y N                N wheel notches, negative up

Coordinates are layout pixels; the extent is the nested session's single output. Uses WAYLAND_DISPLAY,
so it only ever reaches the compositor that variable names (scripts/dev-nested.sh sets the nested one).
"""

import os
import socket
import struct
import sys
import time

W, H = int(os.environ.get("VP_WIDTH", "2560")), int(os.environ.get("VP_HEIGHT", "1440"))
BTN = {"left": 0x110, "right": 0x111}


class Wl:
    def __init__(self):
        path = os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"])
        self.s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.s.connect(path)
        self.next_id = 2
        self.buf = b""

    def new(self):
        i = self.next_id
        self.next_id += 1
        return i

    def send(self, obj, op, payload=b""):
        self.s.sendall(struct.pack("<II", obj, ((8 + len(payload)) << 16) | op) + payload)

    @staticmethod
    def string(s):
        b = s.encode() + b"\0"
        return struct.pack("<I", len(b)) + b + b"\0" * (-len(b) % 4)

    def events(self):
        while True:
            while len(self.buf) >= 8:
                obj, so = struct.unpack("<II", self.buf[:8])
                size = so >> 16
                if len(self.buf) < size:
                    break
                body, self.buf = self.buf[8:size], self.buf[size:]
                yield obj, so & 0xFFFF, body
            chunk = self.s.recv(65536)
            if not chunk:
                raise SystemExit("vpointer: compositor closed the connection")
            self.buf += chunk

    def roundtrip(self, on_event=None):
        cb = self.new()
        self.send(1, 0, struct.pack("<I", cb))  # wl_display.sync
        for obj, op, body in self.events():
            if obj == cb:
                return
            if obj == 1 and op == 0:  # wl_display.error
                oid, code = struct.unpack("<II", body[:8])
                msg = body[12:].split(b"\0")[0].decode()
                raise SystemExit(f"vpointer: protocol error {code} on object {oid}: {msg}")
            if on_event:
                on_event(obj, op, body)


def connect():
    wl = Wl()
    reg = wl.new()
    wl.send(1, 1, struct.pack("<I", reg))  # wl_display.get_registry
    found = {}

    def on_global(obj, op, body):
        if obj == reg and op == 0:
            name, n = struct.unpack("<II", body[:8])
            iface = body[8 : 8 + n - 1].decode()
            found[iface] = (name, struct.unpack("<I", body[8 + n + (-n % 4) :][:4])[0])

    wl.roundtrip(on_global)
    if "zwlr_virtual_pointer_manager_v1" not in found:
        raise SystemExit("vpointer: the compositor has no zwlr_virtual_pointer_manager_v1")
    name, _ = found["zwlr_virtual_pointer_manager_v1"]
    mgr = wl.new()
    wl.send(reg, 0, struct.pack("<I", name) + Wl.string("zwlr_virtual_pointer_manager_v1") + struct.pack("<II", 1, mgr))
    ptr = wl.new()
    wl.send(mgr, 0, struct.pack("<II", 0, ptr))  # create_virtual_pointer(seat: null)
    wl.roundtrip()
    return wl, ptr


def ms():
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


def main(argv):
    wl, ptr = connect()

    def move(x, y):
        wl.send(ptr, 1, struct.pack("<IIIII", ms(), round(x), round(y), W, H))  # motion_absolute
        wl.send(ptr, 4)  # frame
        wl.roundtrip()

    def button(b, down):
        wl.send(ptr, 2, struct.pack("<III", ms(), BTN[b], 1 if down else 0))
        wl.send(ptr, 4)
        wl.roundtrip()

    def scroll(n):
        for _ in range(abs(int(n))):
            d = 1 if n > 0 else -1
            wl.send(ptr, 5, struct.pack("<I", 0))  # axis_source: wheel
            # axis_discrete: vertical, 15 px a notch (24.8 fixed), one notch
            wl.send(ptr, 7, struct.pack("<IIii", ms(), 0, d * 15 * 256, d))
            wl.send(ptr, 4)
            wl.roundtrip()
            time.sleep(0.03)

    def path(x1, y1, x2, y2, steps):
        for i in range(1, steps + 1):
            move(x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps)
            time.sleep(0.016)

    cmd, nums = argv[0], [float(a) for a in argv[1:] if a.replace(".", "", 1).lstrip("-").isdigit()]
    if cmd == "move":
        move(*nums[:2])
    elif cmd == "click":
        move(*nums[:2])
        time.sleep(0.05)
        b = "right" if "right" in argv else "left"
        button(b, True)
        time.sleep(0.05)
        button(b, False)
    elif cmd == "dblclick":
        move(*nums[:2])
        time.sleep(0.05)
        for _ in range(2):
            button("left", True)
            time.sleep(0.03)
            button("left", False)
            time.sleep(0.06)
    elif cmd == "scroll":
        move(*nums[:2])
        time.sleep(0.05)
        scroll(nums[2])
    elif cmd in ("drag", "hover"):
        x1, y1, x2, y2 = nums[:4]
        steps = int(nums[4]) if len(nums) > 4 else 20
        move(x1, y1)
        time.sleep(0.1)
        if cmd == "drag":
            button("left", True)
            time.sleep(0.1)
        path(x1, y1, x2, y2, steps)
        if cmd == "drag":
            time.sleep(0.1)
            button("left", False)
    else:
        raise SystemExit(__doc__)
    time.sleep(0.05)


if __name__ == "__main__":
    main(sys.argv[1:] or ["help"])
