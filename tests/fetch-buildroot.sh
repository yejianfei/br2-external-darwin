#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Usage: tests/fetch-buildroot.sh <version> <dir>
#
# Downloads the Buildroot release tarball into <dir>, checks it against the
# sha256 in the release's .sign file, and extracts it to <dir>/buildroot-<version>.
set -euo pipefail

version=${1:?usage: fetch-buildroot.sh <version> <dir>}
dir=${2:?usage: fetch-buildroot.sh <version> <dir>}
tarball=buildroot-$version.tar.gz
url=https://buildroot.org/downloads/$tarball

mkdir -p "$dir"
cd "$dir"
[ -f "$tarball" ] || curl -fsSL -o "$tarball" "$url"
curl -fsSL -o "$tarball.sign" "$url.sign"

want=$(awk -v f="$tarball" '$1 == "SHA256:" && $3 == f {print $2}' "$tarball.sign")
if command -v sha256sum >/dev/null; then
	have=$(sha256sum "$tarball" | awk '{print $1}')
else
	have=$(shasum -a 256 "$tarball" | awk '{print $1}')
fi
if [ -z "$want" ] || [ "$want" != "$have" ]; then
	echo "$tarball: sha256 mismatch (expected '$want', got '$have')" >&2
	exit 1
fi

rm -rf "buildroot-$version"
tar -xzf "$tarball"
echo "$dir/buildroot-$version"
