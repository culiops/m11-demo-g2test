#!/usr/bin/env bash
# Render atlantis.yaml from the root registry (stdout). Deterministic: no timestamps.
# Usage: [ROOTS_FILE=.github/terraform-roots.json] render-atlantis.sh
set -euo pipefail
roots_file=${ROOTS_FILE:-.github/terraform-roots.json}

jq -r '
  "version: 3",
  "automerge: false",
  "projects:",
  (.terraform_version as $v | .roots[] |
    # when_modified is relative to the project dir: one "../" per dir path segment
    (.dir | sub("/+$"; "") | split("/") | map(select(. != "")) | map("../") | join("")) as $rel |
    "  - name: \(.name)",
    "    dir: \(.dir)",
    "    terraform_version: v\($v)",
    "    autoplan:",
    "      when_modified: \(["*.tf", ".terraform.lock.hcl"] + [.watch[]? | "\($rel)\(.)/**/*.tf"] | map(@json) | "[" + join(", ") + "]")",
    "      enabled: true")
' "$roots_file"
