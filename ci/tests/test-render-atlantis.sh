#!/usr/bin/env bash
# Sourced by run.sh.
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/render-atlantis.sh"
DEMO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

_reg() { # <watch json array> [dir] -> temp registry path
  local f d=${2:-checkout}; f=$(mktemp)
  cat > "$f" <<J
{"terraform_version":"1.15.6","roots":[{"name":"checkout","dir":"$d","watch":$1,"plan_role_var":"TF_PLAN_ROLE_ARN_CHECKOUT","apply_role_var":"TF_APPLY_ROLE_ARN_CHECKOUT"}]}
J
  echo "$f"
}

test_render_matches_golden() {
  local f out want; f=$(_reg '[]')
  out=$(ROOTS_FILE="$f" "$R"); rm -f "$f"
  want='version: 3
automerge: false
projects:
  - name: checkout
    dir: checkout
    terraform_version: v1.15.6
    autoplan:
      when_modified: ["*.tf", ".terraform.lock.hcl"]
      enabled: true'
  [ "$out" = "$want" ] || { echo "golden mismatch"; diff <(echo "$want") <(echo "$out"); return 1; }
}

test_render_includes_watch() {
  local f out; f=$(_reg '["modules/x"]')
  out=$(ROOTS_FILE="$f" "$R"); rm -f "$f"
  grep -qF 'when_modified: ["*.tf", ".terraform.lock.hcl", "../modules/x/**/*.tf"]' <<<"$out" \
    || { echo "watch glob missing:"; echo "$out"; return 1; }
}

test_render_watch_multi_segment_dir() {
  local f out; f=$(_reg '["modules/x"]' a/b/)
  out=$(ROOTS_FILE="$f" "$R"); rm -f "$f"
  grep -qF '"../../modules/x/**/*.tf"]' <<<"$out" \
    || { echo "multi-segment watch glob wrong:"; echo "$out"; return 1; }
}

test_committed_atlantis_is_fresh() {
  (cd "$DEMO" && diff <(ci/render-atlantis.sh) atlantis.yaml)
}
