#!/usr/bin/env bash
# Preflight check for the BYOC lab (macOS).
#
# Usage, from the repository root, after `source ./env.sh`:
#     ./verify.sh                # checks the org alias byoc-org
#     ./verify.sh my-other-alias # checks a different alias
#
# Read-only: it changes nothing on your machine or in your org.

ORG_ALIAS="${1:-byoc-org}"
MIN_SF="2.130.9"
MIN_PLUGIN="2.0.0"   # 2.0.0 renamed the --cpu-size values to Standard_L/XL/2XL/4XL; the docs use them
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"   # -P: physical path, so /tmp and /private/tmp compare equal
FAILS=0

pass() { printf '  [PASS] %s\n' "$1"; }
fail() { printf '  [FAIL] %s\n         -> %s\n' "$1" "$2"; FAILS=$((FAILS + 1)); }

# version_ge A B : true when A >= B (dotted numeric versions)
version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -t. -k1,1n -k2,2n -k3,3n | head -n 1)" = "$2" ]; }

strip_ansi() { sed $'s/\033\\[[0-9;]*m//g'; }

echo "BYOC lab preflight (org alias: $ORG_ALIAS)"
echo

# 1. Git
if command -v git >/dev/null 2>&1; then
  pass "Git $(git --version 2>/dev/null | awk '{print $3}')"
else
  fail "Git not found" "Install it (docs/01-setup.md, Step 1)"
fi

# 2. Salesforce CLI
if command -v sf >/dev/null 2>&1; then
  SF_VER="$(sf --version 2>/dev/null | strip_ansi | grep -oE '@salesforce/cli/[0-9]+\.[0-9]+\.[0-9]+' | cut -d/ -f3)"
  if [ -n "$SF_VER" ] && version_ge "$SF_VER" "$MIN_SF"; then
    pass "Salesforce CLI $SF_VER (>= $MIN_SF)"
  else
    fail "Salesforce CLI ${SF_VER:-unknown} (need >= $MIN_SF)" "Run: sf update   (docs/01-setup.md, Step 2)"
  fi
else
  fail "Salesforce CLI not found" "Install it (docs/01-setup.md, Step 2)"
fi

# 3. Code Extension plugin
PLUGIN_VER="$(sf plugins 2>/dev/null | strip_ansi | awk '$1 == "data-code-extension" {print $2}')"
if [ -n "$PLUGIN_VER" ] && version_ge "$PLUGIN_VER" "$MIN_PLUGIN"; then
  pass "Code Extension plugin $PLUGIN_VER (>= $MIN_PLUGIN)"
else
  fail "Code Extension plugin ${PLUGIN_VER:-not installed} (need >= $MIN_PLUGIN)" \
       "Run: sf plugins install @salesforce/plugin-data-code-extension   (docs/01-setup.md, Step 4)"
fi

# 4. Python 3.11 active (the plugin checks python3 first, then python)
PY_VER="$(python3 --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+')"
case "$PY_VER" in
  3.11.*) pass "python3 is $PY_VER ($(command -v python3))" ;;
  *) fail "python3 is ${PY_VER:-missing} (need exactly 3.11)" "Run: source ./env.sh   (docs/01-setup.md, Part B)" ;;
esac

# 5. The shared venv at the repository root is active
if [ -n "${VIRTUAL_ENV:-}" ] && [ "$(cd "$VIRTUAL_ENV" 2>/dev/null && pwd -P)" = "$REPO_ROOT/.venv" ]; then
  pass "Shared venv active: $VIRTUAL_ENV"
elif [ -n "${VIRTUAL_ENV:-}" ]; then
  fail "A different venv is active: $VIRTUAL_ENV" "Run: deactivate; source ./env.sh   (the lab uses $REPO_ROOT/.venv)"
else
  fail "No venv active" "Run: source ./env.sh"
fi

# 6. pip inside the venv (the plugin runs 'python3 -m pip show')
if python3 -m pip --version >/dev/null 2>&1; then
  pass "pip available in the active Python"
else
  fail "pip missing from the active Python" "Run: uv pip install pip   (or recreate the venv at the repo root: uv venv --python 3.11 --seed .venv)"
fi

# 7. SDK installed
SDK_VER="$(python3 -m pip show salesforce-data-customcode 2>/dev/null | awk '/^Version:/ {print $2}')"
if [ -n "$SDK_VER" ]; then
  pass "salesforce-data-customcode $SDK_VER installed"
else
  fail "salesforce-data-customcode not installed in the active Python" "Run: uv pip install -r requirements-dev.txt   (docs/01-setup.md, Step 7)"
fi

# 8. pipreqs (scan calls it to detect imports for requirements.txt)
if command -v pipreqs >/dev/null 2>&1; then
  pass "pipreqs available (needed by 'scan')"
else
  fail "pipreqs not found" "Run: uv pip install -r requirements-dev.txt   (or use 'scan --no-requirements')"
fi

# 8b. pipreqs >= 0.6 with a plugin < 2.0.1 makes 'scan' write the SDK into requirements.txt
PIPREQS_VER="$(python3 -m pip show pipreqs 2>/dev/null | awk '/^Version:/ {print $2}')"
if [ -n "$PIPREQS_VER" ] && version_ge "$PIPREQS_VER" "0.6.0" && { [ -z "$PLUGIN_VER" ] || ! version_ge "$PLUGIN_VER" "2.0.1"; }; then
  fail "pipreqs $PIPREQS_VER with plugin ${PLUGIN_VER:-?}: 'scan' will add salesforce-data-customcode to requirements.txt and 'zip' will fail" \
       "Run: uv pip install -r requirements-dev.txt   (pins pipreqs<0.6), or upgrade the plugin to >= 2.0.1"
elif [ -n "$PIPREQS_VER" ]; then
  pass "pipreqs $PIPREQS_VER works with plugin ${PLUGIN_VER:-?}"
fi

# 8c. No use case lists packages in requirements.txt (the lab's code needs none; the runtime provides the SDK)
NONEMPTY=""
for req in "$REPO_ROOT"/use-cases/*/requirements.txt; do
  [ -f "$req" ] || continue
  if grep -qvE '^[[:space:]]*(#|$)' "$req"; then NONEMPTY="$NONEMPTY ${req#$REPO_ROOT/}"; fi
done
if [ -z "$NONEMPTY" ]; then
  pass "Use case requirements.txt files are empty (no dependency build needed)"
else
  fail "requirements.txt lists packages in:$NONEMPTY" "Delete the package lines (e.g. salesforce-data-customcode); keep only the comment line"
fi

# 9. Java 17 on JAVA_HOME
if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/java" ]; then
  J_VER="$("$JAVA_HOME/bin/java" -version 2>&1 | head -n 1 | grep -oE '"[0-9][^"]*"' | tr -d '"')"
  case "$J_VER" in
    17|17.*) pass "JAVA_HOME is Java $J_VER ($JAVA_HOME)" ;;
    *) fail "JAVA_HOME is Java ${J_VER:-unknown} (need 17)" "Run: source ./env.sh   (docs/01-setup.md, Step 8)" ;;
  esac
else
  fail "JAVA_HOME not set or not a JDK" "Run: source ./env.sh   (docs/01-setup.md, Step 8 and Part B)"
fi

# 10. Org alias authorized and connected
ORG_JSON="$(sf org display --target-org "$ORG_ALIAS" --json 2>/dev/null)"
if printf '%s' "$ORG_JSON" | grep -q '"connectedStatus": *"Connected"'; then
  pass "Org alias '$ORG_ALIAS' is connected"
else
  STATUS="$(printf '%s' "$ORG_JSON" | grep -oE '"connectedStatus": *"[^"]*"' | cut -d'"' -f4)"
  fail "Org alias '$ORG_ALIAS' is ${STATUS:-not authorized}" "Run: sf org login web --alias $ORG_ALIAS   (docs/02-authorize-org.md)"
fi

echo
if [ "$FAILS" -eq 0 ]; then
  echo "All checks passed. Continue with a use case (README, Part 2)."
  exit 0
fi
echo "$FAILS check(s) failed. Fix them and run ./verify.sh again."
exit 1
