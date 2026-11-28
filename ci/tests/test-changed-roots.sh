#!/usr/bin/env bash
# Sourced by run.sh. Each test_* builds a temp git repo and runs ci/changed-roots.sh in it.
CR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/changed-roots.sh"
BOTH='{"TF_PLAN_ROLE_ARN_CHECKOUT":"arn:p1","TF_APPLY_ROLE_ARN_CHECKOUT":"arn:a1","TF_PLAN_ROLE_ARN_OTHER":"arn:p2","TF_APPLY_ROLE_ARN_OTHER":"arn:a2"}'

_g() { git -c user.name=t -c user.email=t@example.invalid "$@"; }

# mkrepo: creates a temp repo (cwd afterwards), commits the fixture, sets BASE.
_mkrepo() {
  T=$(mktemp -d)
  trap 'rm -rf "$T"' EXIT
  cd "$T" || return 1
  git init -q -b main .
  mkdir -p checkout checkout-old modules/x other .github
  echo a > checkout/main.tf; echo a > checkout-old/main.tf; echo a > README.md
  echo a > modules/x/main.tf; echo a > other/main.tf; echo a > other/outputs.tf
  cat > .github/terraform-roots.json <<'J'
{"terraform_version":"1.15.6","roots":[
 {"name":"checkout","dir":"checkout","watch":["modules/x"],"plan_role_var":"TF_PLAN_ROLE_ARN_CHECKOUT","apply_role_var":"TF_APPLY_ROLE_ARN_CHECKOUT"},
 {"name":"other","dir":"other","watch":[],"plan_role_var":"TF_PLAN_ROLE_ARN_OTHER","apply_role_var":"TF_APPLY_ROLE_ARN_OTHER"}]}
J
  _g add -A && _g commit -qm base
  BASE=$(git rev-parse HEAD)
}

# _run <mode> <vars_json>: commit working tree changes, print selected names as JSON.
_run() {
  _g add -A && _g commit -qm change --allow-empty
  MODE="$1" VARS_JSON="$2" "$CR" "$BASE" HEAD | jq -c '[.[].name]'
}

_expect() { [ "$1" = "$2" ] || { echo "expected $2, got $1"; return 1; }; }

test_root_file_change_selected() {
  _mkrepo; echo b >> checkout/main.tf
  _expect "$(_run plan "$BOTH")" '["checkout"]'
}
test_readme_only_selects_nothing() {
  _mkrepo; echo b >> README.md
  _expect "$(_run plan "$BOTH")" '[]'
}
test_prefix_collision() {
  _mkrepo; echo b >> checkout-old/main.tf
  _expect "$(_run plan "$BOTH")" '[]'
}
test_watch_prefix_selects_root() {
  _mkrepo; echo b >> modules/x/main.tf
  _expect "$(_run plan "$BOTH")" '["checkout"]'
}
test_deleted_file_counts() {
  _mkrepo; rm other/outputs.tf
  _expect "$(_run plan "$BOTH")" '["other"]'
}
test_missing_dir_skipped() {
  _mkrepo; rm -r other
  _expect "$(_run plan "$BOTH")" '[]'
}
test_inert_without_vars() {
  _mkrepo; echo b >> checkout/main.tf
  _expect "$(_run plan '{}')" '[]'
}
test_mode_selects_var() {
  _mkrepo; echo b >> checkout/main.tf
  _g add -A && _g commit -qm change
  local v='{"TF_APPLY_ROLE_ARN_CHECKOUT":"arn:a1"}' p a
  p=$(MODE=plan VARS_JSON="$v" "$CR" "$BASE" HEAD | jq -c '[.[].name]')
  a=$(MODE=apply VARS_JSON="$v" "$CR" "$BASE" HEAD | jq -c '[.[].name]')
  _expect "$p" '[]' && _expect "$a" '["checkout"]'
}
test_bad_mode_exit_2() {
  _mkrepo
  local rc=0
  MODE=bogus VARS_JSON='{}' "$CR" "$BASE" HEAD >/dev/null 2>&1 || rc=$?
  _expect "$rc" 2
}
test_bad_root_name_exit_2() {
  _mkrepo
  jq '.roots[0].name = "bad\"name"' .github/terraform-roots.json > r.json && mv r.json .github/terraform-roots.json
  _g add -A && _g commit -qm bad
  local rc=0
  MODE=plan VARS_JSON="$BOTH" "$CR" "$BASE" HEAD >/dev/null 2>&1 || rc=$?
  _expect "$rc" 2
}
