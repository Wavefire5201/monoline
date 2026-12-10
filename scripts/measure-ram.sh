#!/usr/bin/env bash
# USS / PSS / JS heap of monoline in the nested session: idle, then after each kind of launcher use.
# Needs `scripts/dev-nested.sh start`. CLIP_DB=/path/to/clipboard.db measures with a copy of that history;
# the default is empty.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/ram-config MONOLINE_STATE_DIR=$PWD/.dev/ram-state
rm -rf "$MONOLINE_STATE_DIR"
mkdir -p "$MONOLINE_STATE_DIR"
[[ -n ${CLIP_DB:-} ]] && sqlite3 "$CLIP_DB" ".backup '$MONOLINE_STATE_DIR/clipboard.db'"
m() {
  local pid
  pid=$(pgrep -g "$(cat .dev/qs.pgid)" -x 'qs|quickshell')
  python3 - "$pid" "$1" << 'EOF'
import re, sys
pid, label = sys.argv[1], sys.argv[2]
uss = pss = js = 0; name = ""
for l in open(f"/proc/{pid}/smaps"):
    if re.match(r"^[0-9a-f]+-[0-9a-f]+ ", l):
        f = l.split(); name = f[5] if len(f) > 5 else ""
    elif l.startswith(("Private_Clean:", "Private_Dirty:")):
        kb = int(l.split()[1]); uss += kb; js += kb if "JSGCHeap" in name else 0
    elif l.startswith("Pss:"):
        pss += int(l.split()[1])
print(f"{label:<34} USS {uss/1024:6.1f} MB   PSS {pss/1024:6.1f} MB   JS heap {js/1024:4.1f} MB")
EOF
}
$D run --dbus
sleep 8
m "idle (bar, notifications, OSD)"
for _ in 1 2 3 4 5; do
  $D ipc launcher toggle
  sleep 0.5
  $D type 'fi'
  sleep 0.4
  $D type -k Down
  $D type -k Escape
  sleep 0.4
done
sleep 2
m "+ 5 app searches"
for _ in 1 2 3; do
  $D ipc launcher open clip
  sleep 2.5
  $D type -k Down
  $D type -k Down
  sleep 0.4
  $D type -k Escape
  sleep 0.4
done
sleep 2
m "+ 3 clipboard opens"
for _ in 1 2 3; do
  $D ipc launcher open emoji
  sleep 0.8
  $D type 'heart'
  sleep 0.4
  $D type -k Escape
  sleep 0.3
  $D ipc launcher toggle
  sleep 0.4
  $D type '12*7 + sqrt(2)'
  sleep 1.2
  $D type -k Escape
  sleep 0.3
done
sleep 2
m "+ 3 emoji and calculator uses"
sleep 30
m "30 s later"
