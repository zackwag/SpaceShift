#!/usr/bin/env bash
set -euo pipefail

REPO="${1:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"
if [ "$#" -gt 0 ]; then shift; fi
CHECKS=("Conventional Commits" "$@")

BRANCH="$(gh api "repos/$REPO" -q .default_branch)"

echo "Configuring $REPO (default branch: $BRANCH)"

gh api -X PATCH "repos/$REPO" \
  -F allow_squash_merge=true \
  -F allow_merge_commit=false \
  -F allow_rebase_merge=false \
  -F delete_branch_on_merge=true \
  -F squash_merge_commit_title=PR_TITLE \
  -F use_squash_pr_title_as_default=true \
  -F has_wiki=false \
  -F has_projects=false >/dev/null

gh api -X PUT "repos/$REPO/vulnerability-alerts" >/dev/null 2>&1 || true
gh api -X PUT "repos/$REPO/automated-security-fixes" >/dev/null 2>&1 || true
gh api -X PATCH "repos/$REPO" -f 'security_and_analysis[secret_scanning][status]=enabled' >/dev/null 2>&1 || true

gh api -X PUT "repos/$REPO/actions/permissions/workflow" \
  -f default_workflow_permissions=read \
  -F can_approve_pull_request_reviews=true >/dev/null

secrets=$(gh secret list -R "$REPO" --json name -q '.[].name' 2>/dev/null || true)
if ! grep -qx RELEASE_PLEASE_TOKEN <<<"$secrets"; then
  echo "Warning: $REPO has no RELEASE_PLEASE_TOKEN secret, so release-please will fail until it's set:"
  echo "  gh secret set RELEASE_PLEASE_TOKEN -R $REPO"
fi

if [ "${#CHECKS[@]}" -gt 0 ]; then
  contexts_json=$(printf '%s\n' "${CHECKS[@]}" | jq -R . | jq -s .)
  status_checks_json="{\"strict\": false, \"contexts\": $contexts_json}"
else
  status_checks_json="null"
fi

payload=$(cat <<JSON
{
  "required_status_checks": $status_checks_json,
  "enforce_admins": true,
  "required_pull_request_reviews": null,
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false,
  "required_linear_history": false
}
JSON
)

set +e
protect_out=$(echo "$payload" | gh api -X PUT "repos/$REPO/branches/$BRANCH/protection" --input - 2>&1)
protect_status=$?
set -e

if [ "$protect_status" -ne 0 ]; then
  if grep -q "Upgrade to GitHub Pro" <<<"$protect_out"; then
    echo "Squash-merge-only applied. Branch protection SKIPPED: private repos need GitHub Pro."
    exit 0
  fi
  echo "Squash-merge-only applied. Branch protection FAILED:"
  echo "$protect_out"
  exit 1
fi

echo "Done: $REPO's $BRANCH branch is protected and squash-merge-only."
