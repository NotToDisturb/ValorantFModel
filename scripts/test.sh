#!/usr/bin/env bash
# Runs the CUE4Parse tests on a commit from a bundle. Usage: test.sh <bundle> <sha>
set -euo pipefail
bundle=$(realpath "$1")
sha=$2
git clone -q --no-checkout https://github.com/FabianFG/CUE4Parse c4p-test
cd c4p-test
git fetch -q "$bundle" '+refs/heads/ci-*:refs/heads/ci-*'
git checkout -q --detach "$sha"
git submodule update -q --init --recursive
project=CUE4Parse.Tests/CUE4Parse.Tests.csproj
dotnet test "$project" --configuration Release
CUE4PARSE_FIXTURE_ENGINE=UE6_0 dotnet test "$project" --configuration Release --no-build \
  --filter "FullyQualifiedName~CUE4Parse.Tests.Fixtures"
