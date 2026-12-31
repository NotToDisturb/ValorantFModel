#!/usr/bin/env bash
# Keeps one open issue per problem. Usage: report.sh <title> <ok|broken> <details>
set -euo pipefail
title=$1 state=$2 details=$3
number=$(gh issue list -R "$GITHUB_REPOSITORY" --state open --limit 100 --json number,title,author \
  | jq -r --arg t "$title" 'map(select(.title == $t and (.author.login | test("github-actions")))) | .[0].number // empty')
if [[ $state == ok ]]; then
  if [[ -n $number ]]; then
    gh issue close "$number" -R "$GITHUB_REPOSITORY" --comment "Fixed in $RUN_URL"
  fi
  exit 0
fi
body="$details

Last failing run: $RUN_URL"
if [[ -n $number ]]; then
  gh issue edit "$number" -R "$GITHUB_REPOSITORY" --body "$body"
else
  gh issue create -R "$GITHUB_REPOSITORY" --title "$title" --body "$body"
fi
