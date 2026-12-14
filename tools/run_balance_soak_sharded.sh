#!/bin/zsh
# Sharded AI-vs-AI balance soak: one headless Godot per faction-as-A shard,
# run in parallel, field win-share guardrail aggregated across shards.
# Post-merge matches run several real-time minutes each, so the serial
# 56-match probe takes hours; eight shards finish in roughly one shard's time.
#
# Usage: tools/run_balance_soak_sharded.sh [out_dir] [per_shard_timeout_s]
set -u
cd "$(dirname "$0")/.." || exit 1
OUT="${1:-/tmp/v1run/soak_shards}"
TIMEOUT="${2:-7200}"
FACTIONS=(dardanor mirgath verdant ashen sahanar granmar pirust houndar)
mkdir -p "$OUT"
rm -f "$OUT"/*.log

echo "[soak] launching ${#FACTIONS[@]} shards (timeout ${TIMEOUT}s each) -> $OUT"
pids=()
for f in $FACTIONS; do
  ( BOTE_SOAK_FACTION_A="$f" perl -e 'alarm shift; exec "/bin/zsh","-c",shift' "$TIMEOUT" \
      "nice -n 19 .bin/godot --headless --path . --scene res://scenes/tests/ai_vs_ai_balance_soak_probe.tscn" \
      > "$OUT/$f.log" 2>&1 ) &
  pids+=($!)
done
fail=0
for pid in $pids; do
  wait "$pid" || fail=1
done

echo "[soak] aggregating"
python3 - "$OUT" <<'PYEOF'
import json, sys, pathlib, re
out = pathlib.Path(sys.argv[1])
wins, total = {}, {}
shards_ok = 0
for log in sorted(out.glob("*.log")):
    text = log.read_text(errors="replace")
    m = re.search(r"\[AI_BALANCE_REPORT\] (\{.*)", text, re.S)
    if not m:
        print(f"  MISSING REPORT: {log.name}")
        continue
    # Report is pretty-printed JSON to end of output (trailing lines after
    # the closing brace are engine shutdown noise — find the balanced end).
    raw = m.group(1)
    depth = 0
    for i, ch in enumerate(raw):
        if ch == "{": depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                raw = raw[: i + 1]
                break
    report = json.loads(raw)
    shards_ok += 1
    for faction, row in report.get("results", {}).items():
        # Match the probe's definition: share = wins / decided (draws excluded).
        wins[faction] = wins.get(faction, 0) + int(row.get("wins", 0))
        total[faction] = total.get(faction, 0) + int(row.get("wins", 0)) + int(row.get("losses", 0))
print(f"  shards with reports: {shards_ok}/8")
end_by = {}
win_by = {}
map_rows = {}
for log in sorted(out.glob("*.log")):
    text = log.read_text(errors="replace")
    m = re.search(r"\[AI_BALANCE_REPORT\] (\{.*)", text, re.S)
    if not m:
        continue
    raw = m.group(1)
    depth = 0
    for i, ch in enumerate(raw):
        if ch == "{": depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                raw = raw[: i + 1]
                break
    for row in json.loads(raw).get("matchups", []):
        end_by[row.get("ended_by","?")] = end_by.get(row.get("ended_by","?"), 0) + 1
        key = (row.get("winner","?"), row.get("ended_by","?"))
        win_by[key] = win_by.get(key, 0) + 1
        map_rows.setdefault(row.get("map","?"), []).append(row.get("winner","?"))
if end_by:
    print(f"  end reasons: {end_by}")
    for (w, e), n in sorted(win_by.items(), key=lambda kv: -kv[1])[:8]:
        print(f"    {w:<10} via {e}: {n}")
    for mp, winners in sorted(map_rows.items()):
        print(f"    map {mp:<22} games {len(winners)}")
print(f"  {'faction':<10} {'wins':>5} {'games':>6} {'share':>7}")
worst = ("", 0.0)
for f in sorted(total, key=lambda k: -(wins.get(k,0)/max(1,total[k]))):
    share = wins.get(f, 0) / max(1, total[f])
    print(f"  {f:<10} {wins.get(f,0):>5} {total[f]:>8} {share:>6.1%}")
    if share > worst[1]:
        worst = (f, share)
limit = 0.60
if shards_ok < 8:
    print("[soak] INCOMPLETE — not all shards reported")
    sys.exit(1)
if worst[1] > limit:
    print(f"[soak] FAIL — {worst[0]} field win share {worst[1]:.1%} exceeds {limit:.0%}")
    sys.exit(1)
print(f"[soak] PASS — max field win share {worst[1]:.1%} (limit {limit:.0%})")
PYEOF
agg=$?
[ $fail -ne 0 ] && echo "[soak] note: one or more shard processes exited nonzero (timeout/kill)"
exit $agg
