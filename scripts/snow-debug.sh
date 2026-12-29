#!/usr/bin/env bash
# snow debug loop: restart the shell, screenshot the bar strip, measure piles.
#   ./snow-debug.sh [wait-seconds]     (debug physics is forced on)
# Output: ~/tmp/snow-dbg/<ts>.png (+ -bar.png crop, 2x) and pixel runs.
set -euo pipefail

WAIT="${1:-7}"
DIR="$HOME/tmp/snow-dbg"
mkdir -p "$DIR"

pkill -9 -x quickshell || true
sleep 1
setsid -f quickshell >/dev/null 2>&1
sleep "$WAIT"

# debug physics on — AFTER the restart (the toggle lives in the fresh shell)
ST="$(qs ipc call snow status 2>/dev/null || echo off)"
if [[ $ST != *"debug=true"* ]]; then
    qs ipc call snow debug >/dev/null 2>&1
    sleep 1
fi

TS="$(date +%H%M%S)"
grim "$DIR/$TS.png"

python3 - "$DIR/$TS.png" <<'EOF'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert('RGB')
w, _ = im.size
px = im.load()
im.crop((0, 0, 1920, 52)).resize((3840, 104), Image.LANCZOS).save(sys.argv[1].replace('.png', '-bar.png'))
print("snow runs:")
for y in range(5, 50):
    runs, start = [], None
    for x in range(w):
        r, g, b = px[x, y]
        ok = r > 170 and g > 170 and b > 170
        if ok and start is None:
            start = x
        elif not ok and start is not None:
            if x - start > 25:
                runs.append((start, x))
            start = None
    if start is not None and w - start > 25:
        runs.append((start, w))
    if runs:
        print(f"  y={y}: {runs}")
EOF
echo "crop: $DIR/$TS-bar.png"
