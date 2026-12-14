#!/usr/bin/env bash
# Fetches the Mesen pack risa's tests run on: the release mesen.json pins (mesen-<version>-<platform>.rppack from
# <repo>'s v<version> release), checked against mesen.json's SHA-256 for the platform and unpacked into
# <out dir>/<version>, the version folder `retroplug-cli --pack` takes. The release is public, so no token is needed.
#
#   tools/fetch-mesen.sh <out dir> [<platform>]
#
# <platform> defaults to this machine's: linux-x64, linux-arm64, macos-universal or windows-x64. Needs curl, CMake and
# Node.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:?usage: tools/fetch-mesen.sh <out dir> [<platform>]}"
platform="${2:-}"
if [ -z "$platform" ]; then
	case "$(uname -s)-$(uname -m)" in
		Linux-x86_64) platform=linux-x64 ;;
		Linux-aarch64 | Linux-arm64) platform=linux-arm64 ;;
		Darwin-*) platform=macos-universal ;;
		MINGW*-x86_64 | MSYS*-x86_64 | CYGWIN*-x86_64) platform=windows-x64 ;;
		*) echo "fetch-mesen: no pack platform for $(uname -s) $(uname -m)" >&2; exit 2 ;;
	esac
fi
# json <file> <member>: one member of a JSON file.
json() {
	node -e 'console.log(require(require("path").resolve(process.argv[1]))[process.argv[2]])' "$1" "$2"
}
repo="$(json "$here/mesen.json" repo)"
version="$(json "$here/mesen.json" version)"
want="$(node -e 'const s = (require(require("path").resolve(process.argv[1])).sha256 || {})[process.argv[2]];
if (!s) { console.error("fetch-mesen: mesen.json pins no sha256 for " + process.argv[2]); process.exit(1); }
console.log(s);' "$here/mesen.json" "$platform")"
asset="mesen-$version-$platform.rppack"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
curl -fsSL --retry 3 -o "$work/$asset" "https://github.com/$repo/releases/download/v$version/$asset"
got="$(node -e 'const c = require("crypto"), f = require("fs");
console.log(c.createHash("sha256").update(f.readFileSync(process.argv[1])).digest("hex"));' "$work/$asset")"
if [ "$got" != "$want" ]; then
	echo "fetch-mesen: $asset has SHA-256 $got, and mesen.json pins $want" >&2
	exit 1
fi

# Only a folder this script made (one holding Mesen's pack.json), or an empty one, is replaced.
dest="$out/$version"
if [ -e "$dest" ] && [ -n "$(ls -A "$dest")" ] && [ ! -f "$dest/pack.json" ]; then
	echo "fetch-mesen: $dest exists and is not a pack folder; refusing to replace it" >&2
	exit 2
fi
rm -rf "$dest"
mkdir -p "$dest"
(cd "$dest" && cmake -E tar xf "$work/$asset")
[ "$(json "$dest/pack.json" id)" = mesen ] || { echo "fetch-mesen: $asset is not the mesen pack" >&2; exit 1; }
[ "$(json "$dest/pack.json" version)" = "$version" ] ||
	{ echo "fetch-mesen: $asset is not Mesen $version" >&2; exit 1; }
echo "fetch-mesen: Mesen $version ($platform) in $dest"
