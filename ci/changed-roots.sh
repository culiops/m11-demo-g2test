#!/usr/bin/env bash
# Select the Terraform roots a diff touches.
# Usage: MODE=plan|apply [VARS_JSON='{...}'] [ROOTS_FILE=...] changed-roots.sh <base> <head>
# Prints a compact JSON array of registry root objects (registry order). A root is selected when
#   - its dir (or a watch prefix) contains a file changed between <base> and <head> (exact "prefix/" match),
#   - the dir exists at <head> (git cat-file, not the working tree), and
#   - the role variable for MODE is a non-empty key in VARS_JSON (no variable => the root is inert).
set -euo pipefail

if [ "$#" -ne 2 ]; then echo "usage: changed-roots.sh <base> <head>" >&2; exit 2; fi
base=$1; head=$2
mode=${MODE:-}
vars=${VARS_JSON:-"{}"}
roots_file=${ROOTS_FILE:-.github/terraform-roots.json}

case "$mode" in
  plan)  var_field=plan_role_var ;;
  apply) var_field=apply_role_var ;;
  *) echo "MODE must be plan or apply (got '${mode}')" >&2; exit 2 ;;
esac
if ! [ -r "$roots_file" ] || ! jq -e '.roots | type == "array"' "$roots_file" >/dev/null 2>&1; then
  echo "cannot read registry: $roots_file" >&2; exit 2
fi
if ! jq -e 'all(.roots[]; (.name | type == "string") and (.name | test("^[a-z0-9-]+$")))' "$roots_file" >/dev/null 2>&1; then
  echo "registry has a root name not matching ^[a-z0-9-]+\$" >&2; exit 2
fi
if ! jq -e 'type == "object"' <<<"$vars" >/dev/null 2>&1; then
  echo "VARS_JSON must be a JSON object" >&2; exit 2
fi

# --no-renames lists both sides of a rename as separate paths.
changed=$(git diff --no-renames --name-only "$base" "$head")

selected=()
while IFS= read -r root; do
  dir=$(jq -r '.dir' <<<"$root")
  var=$(jq -r --arg f "$var_field" '.[$f] // ""' <<<"$root")
  [ -n "$var" ] || continue
  jq -e --arg k "$var" '(.[$k] // "") | tostring | length > 0' <<<"$vars" >/dev/null || continue
  git cat-file -e "$head:$dir" 2>/dev/null || continue
  hit=0
  while IFS= read -r prefix; do
    [ -n "$prefix" ] || continue
    prefix=${prefix%/}
    while IFS= read -r path; do
      case "$path" in "$prefix"/*) hit=1; break ;; esac
    done <<<"$changed"
    [ "$hit" -eq 1 ] && break
  done < <(jq -r '.dir, (.watch[]?)' <<<"$root")
  [ "$hit" -eq 1 ] && selected+=("$(jq -c '.' <<<"$root")")
done < <(jq -c '.roots[]' "$roots_file")

if [ "${#selected[@]}" -eq 0 ]; then echo '[]'; else printf '%s\n' "${selected[@]}" | jq -sc '.'; fi
