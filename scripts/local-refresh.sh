#!/bin/bash
# Weekly refresh of the sources that answer only Philippine connections.
#
# Two sources cannot be refreshed from GitHub's runners (docs/data-pipelines.md):
#
#   fdpp.dilg.gov.ph   refuses connections from outside the Philippines
#   cmci.dti.gov.ph    answers 403 to datacenter addresses (GitHub, Singapore
#                      and other cloud ranges; a Philippine line works)
#
# Their pipelines therefore run here, on a maintainer's Mac, from a dedicated
# clone so nothing touches the working copy. The job gates on the full check
# and — only when something substantive changed — pushes branch data/ph-refresh
# and opens or updates a review issue. It never pushes to main: a person still
# reviews and merges (ADR 0004, ADR 0016).
#
# A source that fails is reported in an issue of its own, because no GitHub run
# watches these two any more; silence would otherwise look like success.
#
# Written for macOS's /bin/bash 3.2. Run it by hand with: scripts/local-refresh.sh
set -uo pipefail

REPO="${BETTERCALATAGAN_REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
GH_REPO=marcxxv/bettercalatagan
BRANCH=data/ph-refresh
CHANGED_TITLE='Philippines-only refresh ready for review'
FAILED_TITLE='Philippines-only refresh failed'

log() { printf '%s %s\n' "$(date -u +%FT%TZ)" "$*"; }

# --- Outcomes, one per step ------------------------------------------------
scratch=$(mktemp -d) || exit 1
cleanup() {
  if [ "${refresh_started:-}" = true ]; then
    git restore --source=HEAD --staged --worktree -- src/data/generated data/staging
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT

outcomes=''
record() {
  outcomes="$outcomes$1=$2
"
}
failed_steps() {
  printf '%s' "$outcomes" | sed -n 's/=failure$//p' | tr '\n' ' '
}
failure_count() {
  printf '%s' "$outcomes" | grep -c '=failure$'
}
last_outcome() {
  printf '%s' "$outcomes" | grep -v '^$' | tail -n 1 | sed 's/^[^=]*=//'
}
outcome_table() {
  echo '| Step | Outcome |'
  echo '| --- | --- |'
  printf '%s' "$outcomes" | grep -v '^$' | while IFS='=' read -r name result; do
    echo "| $name | $result |"
  done
}

# Run one pipeline. Failure is recorded, never fatal: the other source still
# gets its turn and the issue says exactly which one broke, with the output
# that shows why — a launchd log nobody opens is not a report.
failed_outputs=''
step() {
  name="$1"
  shift
  log "== $name"
  output=$(mktemp "$scratch/step.XXXXXX") || exit 1
  if "$@" >"$output" 2>&1; then
    cat "$output"
    record "$name" success
    rm -f "$output"
  else
    status=$?
    cat "$output"
    record "$name" failure
    failed_outputs="$failed_outputs$name|$output
"
    log "!! $name failed (exit $status)"
  fi
}

# The last lines of each failed step, for the failure issue.
failed_evidence() {
  printf '%s' "$failed_outputs" | while IFS='|' read -r name file; do
    [ -n "$name" ] || continue
    echo "#### $name"
    echo
    echo '```'
    tail -n 15 "$file" 2>/dev/null | sed -e 's/[[:space:]]*$//' -e 's@file:///[^ ]*/scripts/@scripts/@g'
    echo '```'
    echo
  done
}

issue_body() {
  title="$1"
  body="$2"
  number=$(gh issue list --repo "$GH_REPO" --state open --search "\"$title\" in:title" --json number --jq '.[0].number // empty')
  if [ -n "$number" ]; then
    gh issue edit "$number" --repo "$GH_REPO" --body-file "$body"
  else
    gh issue create --repo "$GH_REPO" --title "$title" --body-file "$body"
  fi
}
close_issue_if_open() {
  title="$1"
  number=$(gh issue list --repo "$GH_REPO" --state open --search "\"$title\" in:title" --json number --jq '.[0].number // empty')
  if [ -n "$number" ]; then
    gh issue close "$number" --repo "$GH_REPO" --comment "A later scheduled run refreshed every Philippine-only source successfully."
  fi
}

# --- Start from a clean origin/main ---------------------------------------
log "Philippine-only refresh in $REPO"
if ! git -C "$REPO" fetch --quiet origin main; then
  body=$(mktemp "$scratch/issue.XXXXXX") || exit 1
  {
    echo 'The scheduled Philippine-only refresh could not fetch `origin/main`.'
    echo
    echo 'See `~/Library/Logs/bettercalatagan-refresh.log` on the maintainer’s Mac.'
  } > "$body"
  issue_body "$FAILED_TITLE" "$body" || true
  exit 1
fi
cd "$REPO" || exit 1
status=$(git status --porcelain) || exit 1
if [ -n "$status" ]; then
  log 'The refresh clone has local changes. Use a clean, dedicated clone.'
  exit 1
fi
git switch --quiet --detach origin/main || exit 1
refresh_started=true

if ! npm ci --silent --no-audit --no-fund; then
  body=$(mktemp "$scratch/issue.XXXXXX") || exit 1
  {
    echo 'The scheduled Philippine-only refresh could not install dependencies (`npm ci`).'
    echo
    echo 'See `~/Library/Logs/bettercalatagan-refresh.log` on the maintainer’s Mac.'
  } > "$body"
  issue_body "$FAILED_TITLE" "$body" || true
  exit 1
fi

# --- The two pipelines ----------------------------------------------------
step 'DILG FDP (stage)' npm run --silent fdp:stage
if [ "$(last_outcome)" = 'success' ]; then
  step 'DILG FDP (promote)' npm run --silent fdp:promote
  if [ "$(last_outcome)" = 'success' ]; then
    step 'DILG SRE (extract)' npm run --silent fdp:extract
  else
    record 'DILG SRE (extract)' 'skipped — promotion failed'
  fi
else
  record 'DILG FDP (promote)' 'skipped — the portal was unreachable'
  record 'DILG SRE (extract)' 'skipped — the portal was unreachable'
fi
step 'DTI CMCI' npm run --silent cmci:fetch

step 'full check' npm run --silent check

report="$scratch/report.md"
out="$scratch/github-output"
if ! GITHUB_OUTPUT="$out" node scripts/data-report.mjs --github > "$report"; then
  record 'change report' failure
fi

# --- Report failure before anything else ----------------------------------
if [ "$(failure_count)" -gt 0 ]; then
  body=$(mktemp "$scratch/issue.XXXXXX") || exit 1
  {
    echo 'The scheduled refresh of the sources that only answer Philippine connections did **not** finish cleanly.'
    echo
    outcome_table
    echo
    echo '### What the failing steps said'
    echo
    failed_evidence
    echo 'Run `scripts/local-refresh.sh` by hand after checking the portal, or read the log at `~/Library/Logs/bettercalatagan-refresh.log`.'
    echo
    cat "$report"
  } > "$body"
  issue_body "$FAILED_TITLE" "$body" || true
fi

if ! grep -qs '^substantive=true' "$out"; then
  log "No substantive change."
  if [ "$(failure_count)" -eq 0 ]; then
    close_issue_if_open "$FAILED_TITLE"
    exit $?
  fi
  exit 1
fi

# A tree that fails its own gate is not reviewable: report it, push nothing.
if printf '%s' "$outcomes" | grep -q '^full check=failure$'; then
  log 'The full check failed; nothing was pushed.'
  exit 1
fi

# --- Something really changed: push a review branch, never main -----------
git switch --quiet -C "$BRANCH" || exit 1
git add src/data/generated data/staging || exit 1
git -c user.name="BetterCalatagan refresh" -c user.email="noreply@github.com" \
  commit --quiet -m "Refresh the Philippines-only sources (DILG disclosures, DTI CMCI)" || exit 1
git push --quiet --force origin "$BRANCH" || exit 1

body=$(mktemp "$scratch/issue.XXXXXX") || exit 1
{
  echo 'The weekly refresh of the sources that only answer Philippine connections found changes.'
  echo
  outcome_table
  echo
  echo "**Review and merge:** https://github.com/$GH_REPO/compare/main...$BRANCH?expand=1"
  echo
  cat "$report"
} > "$body"
issue_body "$CHANGED_TITLE" "$body" || exit 1

log "Pushed $BRANCH and updated the review issue."

if [ "$(failure_count)" -gt 0 ]; then
  exit 1
fi
close_issue_if_open "$FAILED_TITLE"
