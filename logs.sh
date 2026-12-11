#!/usr/bin/env bash
# Show the Data 360 logs of a deployed Code Extension (macOS / Linux).
#
# Usage, from anywhere (the venv is not needed, only sf and python3):
#     ./logs.sh <code-extension-name> [org-alias] [--all-runs] [--errors]
#
#   <code-extension-name>  The --name you deployed with, e.g. geolocation_callout_demo
#   [org-alias]            Defaults to byoc-org
#   --all-runs             Show every run, not only the most recent one
#   --errors               Show only lines that look like errors
#
# Read-only: it runs one query against the DataCustomCodeLogs__dll DLO.

set -u
NAME="${1:-}"
if [ -z "$NAME" ] || [ "${NAME#-}" != "$NAME" ]; then
  sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi
shift
ORG="byoc-org"; ALL_RUNS=0; ERRORS=0
for arg in "$@"; do
  case "$arg" in
    --all-runs) ALL_RUNS=1 ;;
    --errors) ERRORS=1 ;;
    -*) echo "Unknown option: $arg"; exit 1 ;;
    *) ORG="$arg" ;;
  esac
done
case "$NAME" in *\'*|*\"*) echo "Invalid name: $NAME"; exit 1 ;; esac

BODY="$(mktemp)"; OUT="$(mktemp)"
trap 'rm -f "$BODY" "$OUT"' EXIT
printf '{"sql": "SELECT \\"Timestamp__c\\", \\"ExecutionId__c\\", \\"Message__c\\" FROM \\"DataCustomCodeLogs__dll\\" WHERE \\"DataCustomCodeName__c\\" = '"'"'%s'"'"' ORDER BY \\"Timestamp__c\\" ASC LIMIT 2000"}' "$NAME" > "$BODY"

if ! sf api request rest "/services/data/v63.0/ssot/query-sql?dataspace=default" \
      --method POST --body "@$BODY" --target-org "$ORG" > "$OUT" 2>/dev/null; then
  echo "The query failed. Check the org alias ('$ORG') with: sf org display --target-org $ORG"
  exit 1
fi

python3 - "$OUT" "$NAME" "$ORG" "$ALL_RUNS" "$ERRORS" <<'PY'
import json, re, sys
path, name, org, all_runs, errors = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "1", sys.argv[5] == "1"
try:
    data = json.load(open(path))
except ValueError:
    print("Unexpected response:", open(path).read()[:500]); sys.exit(1)
if isinstance(data, list):
    print("Query error:", data[0].get("message", "")[:500]); sys.exit(1)
rows = data.get("data", [])
if not rows:
    print(f"No log lines for '{name}' in '{org}'. Check the name (it's the --name you deployed with),")
    print("and that the run has finished: logs can take a few minutes to appear.")
    sys.exit(0)
runs = []
for _, run, _ in rows:
    if run not in runs:
        runs.append(run)
if not all_runs:
    rows = [r for r in rows if r[1] == runs[-1]]
noise = {"^", "~", ".", ":", ""}
pattern = re.compile(r"error|exception|traceback|failed|warning|file \"entrypoint\.py\"", re.I)
shown = 0
print(f"Code Extension '{name}' in '{org}': {len(runs)} run(s) logged; showing "
      + ("all runs" if all_runs else f"the latest ({runs[-1]})")
      + (", errors only" if errors else "") + "\n")
current = None
for ts, run, msg in rows:
    text = (msg or "").strip()
    if text in noise:
        continue
    if errors and not pattern.search(text):
        continue
    if all_runs and run != current:
        print(f"=== run {run}")
        current = run
    print(f"{ts[:19].replace('T', ' ')}  {text}")
    shown += 1
if shown == 0:
    print("(no matching lines)")
PY
