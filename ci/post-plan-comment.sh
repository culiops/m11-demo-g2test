#!/usr/bin/env bash
# Create or update the sticky plan comment for one root on a PR.
# Usage: post-plan-comment.sh <root-name> <pr-number> <plan-text-file>
# Env: GH_REPO (owner/repo), HEAD_SHA, MERGE_SHA, BASE_SHA, PLAN_EXIT
set -euo pipefail

if [ "$#" -ne 3 ]; then echo "usage: post-plan-comment.sh <root-name> <pr-number> <plan-text-file>" >&2; exit 2; fi
root=$1; pr=$2; plan_file=$3
: "${GH_REPO:?}" "${HEAD_SHA:?}" "${MERGE_SHA:?}" "${BASE_SHA:?}" "${PLAN_EXIT:?}"

if ! [[ "$root" =~ ^[a-z0-9-]+$ ]]; then echo "invalid root name: must match ^[a-z0-9-]+$" >&2; exit 2; fi

marker="<!-- tf-plan:${root} -->"
limit=60000
plan=$(cat "$plan_file")
note=""
if [ "${#plan}" -gt "$limit" ]; then
  plan=${plan:0:limit}
  note=$'\n'"_Plan output truncated to ${limit} characters; see the workflow log for the rest._"
fi
key="plans/${root}/${pr}/${HEAD_SHA}.tfplan"

body=$(jq -rn \
  --arg marker "$marker" --arg root "$root" --arg merge "${MERGE_SHA:0:7}" \
  --arg base "${BASE_SHA:0:7}" --arg head "${HEAD_SHA:0:7}" --arg plan "$plan" \
  --arg note "$note" --arg key "$key" --arg exit "$PLAN_EXIT" '
  "\($marker)\n## Terraform plan — \($root)\n\n" +
  "Plan of the merge commit `\($merge)` (this PR merged into `main` @ `\($base)`), PR head `\($head)`\n\n" +
  "```diff\n\($plan)\n```" + $note + "\n\n" +
  "Plan exit code: `\($exit)`. Plan key: `\($key)`"')

# marker is passed to jq as data (never interpolated into the program); only comments
# authored by the Actions bot are candidates, so a human quoting the marker is never PATCHed.
ids=$(gh api --paginate "repos/${GH_REPO}/issues/${pr}/comments" \
  | jq -r --arg m "$marker" '.[] | select(.user.login == "github-actions[bot]" and (.body | contains($m))) | .id')
id=${ids%%$'\n'*}

payload=$(jq -n --arg body "$body" '{body: $body}')
if [ -n "$id" ]; then
  gh api -X PATCH "repos/${GH_REPO}/issues/comments/${id}" --input - <<<"$payload" >/dev/null
else
  gh api -X POST "repos/${GH_REPO}/issues/${pr}/comments" --input - <<<"$payload" >/dev/null
fi
