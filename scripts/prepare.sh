#!/usr/bin/env bash
# Works out what today's build should contain. Runs git only, never upstream code.
# Moves our commits (SOURCE_BRANCH) onto FModel's pinned CUE4Parse and onto CUE4Parse mainline,
# then writes the results to $OUT as git bundles plus key=value lines in $GITHUB_OUTPUT.
set -euo pipefail

FMODEL_REPO=${FMODEL_REPO:-4sval/FModel}
FMODEL_BRANCH=${FMODEL_BRANCH:-dev}
UPSTREAM=${UPSTREAM:-https://github.com/FabianFG/CUE4Parse}
FORK=${FORK:-https://github.com/NotToDisturb/CUE4Parse}
SOURCE_BRANCH=${SOURCE_BRANCH:-valorant-fmodel}
MAINLINE_BRANCH=${MAINLINE_BRANCH:-valorant-version-options}
RELEASE_REPO=${RELEASE_REPO:-${GITHUB_REPOSITORY:-NotToDisturb/ValorantFModel}}
RELEASE_TAG=${RELEASE_TAG:-valorant-latest}
FORCE=${FORCE:-false}
OUT=${OUT:-$PWD/out}
OUTPUT=${GITHUB_OUTPUT:-/dev/stdout}
MAX_COMMITS=50

mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
emit() { echo "$1=$2" | tee -a "$OUTPUT"; }

fmodel_sha=$(gh api "repos/$FMODEL_REPO/commits/$FMODEL_BRANCH" --jq .sha)
pin=$(gh api "repos/$FMODEL_REPO/contents/CUE4Parse?ref=$fmodel_sha" --jq .sha)
[[ $pin =~ ^[0-9a-f]{40}$ ]] || { echo "No CUE4Parse pin found" >&2; exit 1; }
emit fmodel_sha "$fmodel_sha"
emit pin "$pin"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git clone -q --no-checkout "$FORK" "$work/c4p"
cd "$work/c4p"
git remote add upstream "$UPSTREAM"
git fetch -q --no-tags upstream
git cat-file -e "$pin^{commit}" 2>/dev/null || git fetch -q --no-tags upstream "$pin"

source_sha=$(git rev-parse "origin/$SOURCE_BRANCH")
main_base=$(git rev-parse upstream/master)
emit source_sha "$source_sha"
emit main_base "$main_base"

# Ours = on the source branch but nowhere upstream
mapfile -t commits < <(git rev-list --reverse --no-merges "$source_sha" --not "$pin" --remotes=upstream)
echo "Our commits: ${#commits[@]}"
if (( ${#commits[@]} == 0 || ${#commits[@]} > MAX_COMMITS )); then
  echo "Expected 1 to $MAX_COMMITS commits of ours, found ${#commits[@]}" >&2
  exit 1
fi

# Fixed committer and dates: the same input always gives the same commit ids
export GIT_COMMITTER_NAME="github-actions[bot]"
export GIT_COMMITTER_EMAIL="41898282+github-actions[bot]@users.noreply.github.com"

carry() { # base -> sets result; fails on conflict
  local c
  git checkout -q --force --detach "$1" || return 1
  for c in "${commits[@]}"; do
    if ! GIT_COMMITTER_DATE=$(git show -s --format=%aI "$c") git cherry-pick "$c"; then
      if git diff --quiet HEAD; then git cherry-pick --skip; continue; fi # already upstream
      echo "::error::$(git show -s --format='%h %s' "$c") conflicts on ${1:0:8}"
      git diff --name-only --diff-filter=U
      git cherry-pick --abort
      return 1
    fi
  done
  result=$(git rev-parse HEAD)
}

finish() { # name old_sha base
  if [[ $result == "$2" ]]; then emit "$1_changed" false; else emit "$1_changed" true; fi
  emit "$1_old" "$2"
  emit "$1_sha" "$result"
  git update-ref "refs/heads/ci-$1" "$result"
  git bundle create -q "$OUT/$1.bundle" "refs/heads/ci-$1" --not "$3"
  emit "$1_status" ok
}

# Already on the pin: ship the branch exactly as written
if [[ $(git merge-base "$source_sha" "$pin") == "$pin" && $(git rev-list --count "$pin..$source_sha") == "${#commits[@]}" ]]; then
  result=$source_sha
  finish fm "$source_sha" "$pin"
elif carry "$pin"; then
  finish fm "$source_sha" "$pin"
else
  emit fm_status conflict
fi

main_old=$(git rev-parse -q --verify "origin/$MAINLINE_BRANCH" || true)
if carry "$main_base"; then
  finish main "$main_old" "$main_base"
else
  emit main_status conflict
fi

# The release notes record what the current release was built from
fm_sha=$(git rev-parse -q --verify refs/heads/ci-fm || true)
key="fmodel=$fmodel_sha cue4parse=$fm_sha"
emit build_key "$key"
notes=$(gh release view "$RELEASE_TAG" -R "$RELEASE_REPO" --json body --jq .body 2>/dev/null || true)
if [[ -n $fm_sha && ( $FORCE == true || $notes != *"$key"* ) ]]; then
  emit needs_build true
else
  emit needs_build false
fi
