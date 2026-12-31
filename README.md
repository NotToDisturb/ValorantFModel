# VALORANT FModel builds

Daily builds of [FModel](https://github.com/4sval/FModel) `dev` that can open old VALORANT versions.
Unofficial: please don't report problems with these builds to the FModel team.

**Download:** [latest release](https://github.com/NotToDisturb/ValorantFModel/releases/tag/valorant-latest).
Pick the engine version and options for your VALORANT version in FModel's settings.

FModel's own code is unchanged. Only its CUE4Parse copy gets our extra commits.
FModel's updater installs official builds, which don't have these options.

## Branches

In [NotToDisturb/CUE4Parse](https://github.com/NotToDisturb/CUE4Parse):

| Branch | Based on | Edit it? |
|---|---|---|
| `valorant-fmodel` | the CUE4Parse commit FModel `dev` pins | Yes, only here |
| `valorant-version-options` | CUE4Parse mainline | No, CI rewrites it |

## Each day

1. Move our commits onto FModel's current pin, and onto mainline.
2. Run the CUE4Parse tests on both.
3. Build FModel, if FModel or our commits changed.
4. Update the two branches and the release.

If a step fails, the old release stays and an issue opens here. It closes by itself once fixed.
Mainline problems are only an early warning.

## Changing our commits

CI rewrites `valorant-fmodel` when the pin moves, so update first:

```bash
git switch valorant-fmodel && git pull --rebase
# edit, test, commit
git push
gh workflow run build.yml -R NotToDisturb/ValorantFModel   # or wait for the daily run
```

## Fixing a conflict

The issue names the new pin. In the CUE4Parse clone:

```bash
git fetch upstream && git switch valorant-fmodel && git pull --rebase
git rebase --onto <new pin> "$(git merge-base HEAD upstream/master)"
# fix the conflicts, run the tests
git push --force-with-lease
```

## Setup

`CUE4PARSE_DEPLOY_KEY` is a deploy key with write access to NotToDisturb/CUE4Parse only.
Only the `branches` job can read it, and that job runs no upstream code.
