#!/bin/sh
# Writes a formula for a macOS release tarball to stdout:
#
#   packaging/homebrew/render.sh <formula> <tarball> [url]
#
# <formula> is a template here without .rb.in (blessh). The URL
# defaults to the tarball's asset in the GitHub release of the workspace
# version (tag blessh-vX.Y.Z) of $GITHUB_REPOSITORY (set in GitHub
# Actions; lomalkin/blessh otherwise), so a fork's release points at its
# own assets. Homebrew reads the version from the file
# name (blessh-X.Y.Z-macos.tar.gz).
set -eu
formula=$1 tarball=$2
dir=$(dirname "$0")
ver=$(sed -n 's/^version = "\(.*\)"$/\1/p' "$dir/../../Cargo.toml" | head -n 1)
repo=${GITHUB_REPOSITORY:-lomalkin/blessh}
url=${3:-https://github.com/$repo/releases/download/blessh-v$ver/$(basename "$tarball")}
sha=$(shasum -a 256 "$tarball" | cut -d' ' -f1)
sed -e "s|@URL@|$url|" -e "s|@SHA256@|$sha|" "$dir/$formula.rb.in"
