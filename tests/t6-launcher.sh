#!/usr/bin/env bash
# Task 6: launcher opens, filters as you type, Enter launches and records usage, Esc closes,
# both looks render, and RAM after 5 open/close cycles.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t6-config MONOLINE_STATE_DIR=$PWD/.dev/t6-state
fail() {
  echo "FAIL: $* (lines ${BASH_LINENO[*]})"; exit 1
}
L() { $D ipc launcher "$@"; }
waitfor() {
  local cond=$1 msg=$2
  for _ in $(seq 1 40); do
    eval "$cond" && return 0
    sleep 0.1
  done
  fail "$msg"
}
# x y of a layer surface on HL-TEST, in output-local coordinates.
nested_layer() { (
  source .dev/nested.env
  export HYPRLAND_INSTANCE_SIGNATURE
  hyprctl layers -j | jq -r --arg ns "$1" '.["HL-TEST"].levels[][] | select(.namespace == $ns) | "\(.x - 3000) \(.y)"' | head -1
); }
errors() { $D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign|Unable to assign|is not defined' && fail "QML errors in log" || true; }

# A desktop entry whose Exec leaves a marker file.
data=$PWD/.dev/t6-data
mkdir -p "$data/applications"
cat > "$data/applications/monoline-test.desktop" << EOF
[Desktop Entry]
Type=Application
Name=Monoline Test App
Comment=launcher test target
Exec=touch $PWD/.dev/t6-launched
Icon=kitty
EOF
export XDG_DATA_DIRS=$data:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}
rm -rf "$MONOLINE_STATE_DIR" "$MONOLINE_CONFIG_DIR" .dev/t6-launched

$D run
errors
[[ $(L isOpen) == false ]] || fail "launcher open at startup"

# fzf look: type, Enter launches, usage recorded, launcher closes.
L toggle
waitfor '[[ $(L isOpen) == true ]]' "toggle did not open the launcher"
$D type 'monoline test'
waitfor '[[ $(L results | head -1) == "Monoline Test App" ]]' "typing did not filter to the test app (got: $(L results | head -3 | tr '\n' '|'))"
$D shot .dev/t6-fzf.png
$D type -k Return
waitfor '[[ -f .dev/t6-launched ]]' "Enter did not launch the app"
waitfor '[[ $(L isOpen) == false ]]' "launcher stayed open after launching"
waitfor 'jq -e ".\"monoline-test\".count == 1" "$MONOLINE_STATE_DIR/usage.json" >/dev/null 2>&1' "usage not recorded"

# With many results the first row is highlighted (sample its background right of the title).
# Re-shoot while Hyprland's layer fade-in finishes.
highlighted() {
  local lx ly px
  read -r lx ly < <(nested_layer monoline-launcher)
  for _ in $(seq 1 8); do
    $D shot .dev/t6-sel.png
    px=$(magick .dev/t6-sel.png -format "%[hex:p{$((lx + 300)),$((ly + 70))}]" info:)
    [[ ${px,,} == 2e383c* ]] && return 0
    sleep 0.25
  done
  fail "first row not highlighted after '$1' (pixel #$px)"
}
L toggle
waitfor '[[ $(L isOpen) == true ]]' "launcher did not open"
$D type 'ki'
sleep 0.3
highlighted ki
$D type -k Escape
waitfor '[[ $(L isOpen) == false ]]' "Esc did not close"

# Reopens empty, most-used first; Esc closes.
L toggle
waitfor '[[ $(L isOpen) == true ]]' "launcher did not reopen"
[[ $(L query) == "" ]] || fail "query not reset on reopen: '$(L query)'"
[[ $(L results | head -1) == "Monoline Test App" ]] || fail "most-used app not first for an empty query"
$D type -k Escape
waitfor '[[ $(L isOpen) == false ]]' "Esc did not close"

# The window stays mapped between opens: a reopen is a repaint, typing reaches the prompt, and once
# closed the (invisible) launcher must not keep the keyboard.
for i in 1 2 3; do
  L toggle
  waitfor '[[ $(L isOpen) == true ]]' "launcher did not reopen ($i)"
  sleep 0.2
  ms=$(L openMs)
  ((ms >= 0 && ms < 30)) || fail "reopen $i took $ms ms to its first frame (want < 30)"
  $D type 'zq'
  waitfor '[[ $(L query) == zq ]]' "typing after reopen $i did not reach the prompt: '$(L query)'"
  $D type -k Escape
  waitfor '[[ $(L isOpen) == false ]]' "Esc did not close ($i)"
  $D type 'xx'
  sleep 0.2
  [[ $(L query) == zq ]] || fail "closed launcher still takes keys: query '$(L query)'"
done

# The wheel glides: one notch moves 3 rows, eased (mid-glide it is part way there).
L toggle
waitfor '[[ $(L isOpen) == true ]]' "launcher did not reopen"
y0=$(L listY)
L scroll 1
sleep 0.04
ymid=$(L listY)
sleep 0.4
y1=$(L listY)
((y1 > y0)) || fail "wheel notch did not scroll ($y0 -> $y1)"
((ymid > y0 && ymid < y1)) || echo "NOTE: mid-glide sample $ymid not between $y0 and $y1 (timing)"
$D type -k Escape
waitfor '[[ $(L isOpen) == false ]]' "Esc did not close"

# Typing stays fast: each keystroke's search (all providers, with the real clipboard history) took ~100 ms
# before haystacks were prepared once and searches narrowed; now ~5 ms. Budget generously for load.
L toggle
waitfor '[[ $(L isOpen) == true ]]' "launcher did not reopen"
sleep 0.8
L perfReset
for c in f i r e f o x; do
  $D type $c
  sleep 0.07
done
for _ in 1 2 3 4 5 6 7; do
  $D type -k BackSpace
  sleep 0.07
done
sleep 0.3
read -r med max < <(L perf | jq -r '[.[] | select(.k=="search") | .ms] | sort | "\(.[length/2|floor]) \(max)"')
echo "search per keystroke: median $med ms, max $max ms"
((med <= 15 && max <= 50)) || fail "launcher search too slow: median $med ms, max $max ms (want <= 15 / 50)"
$D type -k Escape
waitfor '[[ $(L isOpen) == false ]]' "Esc did not close"

# Help: "?" lists the keys, clipboard shortcuts, glyphs and bar segments; typing filters it; ^/ toggles it.
L toggle
waitfor '[[ $(L isOpen) == true && $(L settled) == true ]]' "launcher did not reopen for help"
$D type '?'
waitfor '[[ $(L mode) == help ]]' "? did not open help (mode '$(L mode)')"
h=$(L results)
for want in "paste" "pin / unpin" "delete from history" "calculator answer" "system overview"; do
  [[ $h == *"$want"* ]] || fail "help lacks '$want'"
done
$D type 'pin'
waitfor '[[ $(L results | head -1) == "pin / unpin"* ]]' "help filter: $(L results | head -2 | tr '\n' '|')"
$D type -M ctrl / -m ctrl
waitfor '[[ $(L mode) == "" ]]' "^/ did not leave help"
$D type -M ctrl / -m ctrl
waitfor '[[ $(L mode) == help ]]' "^/ did not open help"
$D type -k Escape
waitfor '[[ $(L isOpen) == false ]]' "Esc did not close help"

# Arrow keys move the selection; Tab cycles modes.
L toggle
waitfor '[[ $(L isOpen) == true ]]' "launcher did not reopen"
$D type -k Down
[[ $(L selected) == 1 ]] || fail "Down did not move the selection ($(L selected))"
$D type -k Tab
[[ $(L mode) != "" ]] || fail "Tab did not change mode"
$D type -k Escape

# Palette look renders live.
$D ipc settings setLauncherLook palette
L open ""
waitfor '[[ $(L isOpen) == true ]]' "palette look did not open"
$D type 'ki'
sleep 0.3
[[ $(L look) == palette ]] || fail "launcher not in palette look"
$D shot .dev/t6-palette.png
$D type -k Escape
$D ipc settings setLauncherLook fzf
errors

# RAM after 5 cycles.
for _ in 1 2 3 4 5; do
  L toggle
  sleep 0.4
  $D type 'fi'
  sleep 0.3
  $D type -k Escape
  sleep 0.3
done
sleep 3
qpid=$(pgrep -g "$(cat .dev/qs.pgid)" -x 'qs|quickshell')
awk '/^Pss:/{p=$2}/^Private_Clean:/{u+=$2}/^Private_Dirty:/{u+=$2}END{printf "RAM after 5 launcher cycles: USS %.1f MB  PSS %.1f MB\n",u/1024,p/1024}' "/proc/$qpid"/smaps_rollup
# The incremental JS GC (Qt 6.8+) lets the heap balloon to 50-110 MB under launcher typing and never
# gives it back; shell.qml turns it off. Guard the heap, not total USS (that varies with the desktop).
js=$(awk '/^[0-9a-f]+-[0-9a-f]+ /{j=($0 ~ /JSGCHeap/)} j&&/^Private_(Clean|Dirty):/{k+=$2} END{print int(k/1024)}' "/proc/$qpid"/smaps)
echo "JS heap: $js MB"
((js < 20)) || fail "JS GC heap is $js MB after 5 cycles (want < 20): is QV4_GC_TIMELIMIT=0 still set?"
# qs links jemalloc; with its default per-thread arenas, freed launcher memory stays in idle arenas
# (175-200 MB here vs ~120 with one). scripts/run.sh sets it; a pragma Env is applied too late.
tr '\0' '\n' < "/proc/$qpid"/environ | grep -qx 'MALLOC_CONF=narenas:1' || fail "qs not started through scripts/run.sh (no MALLOC_CONF=narenas:1)"
uss=$(awk '/^Private_(Clean|Dirty):/{u+=$2} END{print int(u/1024)}' "/proc/$qpid"/smaps_rollup)
((uss < 135)) || fail "USS $uss MB after 5 launcher cycles (want < 135)"
echo "PASS t6-launcher"
