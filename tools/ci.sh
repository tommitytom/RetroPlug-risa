#!/usr/bin/env bash
# Builds and tests risa's RetroPlug pack on its own against a RetroPlug pack SDK (tools/fetch-sdk.sh): the typecheck of
# ts/ and of the tests (test/cli, test/parity) against the SDK's declarations, the pack (its TS halves), checks on what
# it carries and imports, then the CLI tests (test/cli) and the exact goldens (test/parity, deterministic) on the SDK's
# retroplug-cli with the Mesen release mesen.json pins and the built pack, and last the .rppack. The repo's CI runs it
# on every pack platform against the SDK sdk.json pins and mesen.json's Mesen, and retroplug-packs' packs-ci against a
# chosen RetroPlug commit's SDK and the Mesen pack the same run builds (handed over through RETROPLUG_MESEN_PACK).
#
#   tools/ci.sh <sdk dir> <build dir>
#
# Nothing of risa itself is in this repo. The cases that need it (its released ROMs, its demo batteries, the saves its
# own tools wrote) read a local resources tree, handed to the tests as `-- --resources <dir>` (<dir>/roms/risa). With
# RISA_RESOURCES unset (CI) each file whose cases need the tree may skip exactly its count (CLI_SKIPS, PARITY_SKIPS
# below) and any other skip fails; RISA_RESOURCES=<dir> hands the tree over and allows no skip (the full run, by hand).
# RETROPLUG_MESEN_PACK, when set, names a Mesen version folder to test on instead of fetching mesen.json's
# (tools/fetch-mesen.sh). The goldens in test/parity are exact bytes on linux-x64-gnu13 only:
# RP_PARITY_REQUIRE_TARGET=1, RP_RENDER_GOLDEN_REQUIRE_TARGET=1 and RP_KIT_GOLDEN_REQUIRE_TARGET=1 (the repo's
# linux-x64 leg) fail a case off that target rather than let it hold only its self-agreement. Needs CMake 3.27+, Ninja,
# a C and C++ compiler (the MSVC environment on Windows), Node and curl. Fails on the first check that does not hold,
# naming it.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sdk="$(cd "${1:?usage: tools/ci.sh <sdk dir> <build dir>}" && pwd)"
mkdir -p "${2:?usage: tools/ci.sh <sdk dir> <build dir>}"
build="$(cd "$2" && pwd)"
# json <file> <member>: one member of a JSON file.
json() {
	node -e 'console.log(require(require("path").resolve(process.argv[1]))[process.argv[2]])' "$1" "$2"
}
fail() {
	echo "ci: FAILED: $*" >&2
	exit 1
}

# The files whose cases need the resources tree, each with the count of its cases that skip without it (a file
# named here may skip at most that many; one not named may skip none).
CLI_SKIPS="rom-rules=1 oracle=15 dsp-risa-sync=2 dsp-risa-sync-grid=1 dsp-risa-sync-locate=2 layout-220=1 layout-230=1
	kit-boot=2 live-load=1 overlay-live=1 render=5 rom-boot=1 rom-tool-release=2 runtime-live=1 songs-live=1
	working-dirty=1"
PARITY_SKIPS="risa=2 blocks-tiny-risa=3 render-baseline=2"

[ -f "$sdk/retroplug-sdk.json" ] || { echo "ci: $sdk is not a RetroPlug SDK (no retroplug-sdk.json)" >&2; exit 2; }
platform="$(json "$sdk/retroplug-sdk.json" platform)"
echo "ci: RetroPlug SDK $platform at $(json "$sdk/retroplug-sdk.json" commit)"
id="$(json "$here/pack.json" id)"
version="$(json "$here/pack.json" version)"

allow=()
pallow=()
res=()
if [ -n "${RISA_RESOURCES:-}" ]; then
	[ -d "$RISA_RESOURCES/roms/risa" ] || fail "RISA_RESOURCES ($RISA_RESOURCES) holds no roms/risa"
	res=(-- --resources "$(cd "$RISA_RESOURCES" && pwd)")
	echo "ci: the resources tree $RISA_RESOURCES: every case runs, no skip allowed"
else
	for a in $CLI_SKIPS; do allow+=(--allow-skip "$a"); done
	for a in $PARITY_SKIPS; do pallow+=(--allow-skip "$a"); done
	echo "ci: no resources tree (RISA_RESOURCES unset): the public set, each gated file its count of skips"
fi

# The typecheck: the SDK's tsconfig extended over ts/ as the halves are bundled, then over the tests with ES2022
# modules (they await at top level) and the pack: modules declared, written into the build folder so nothing of it is
# tracked, and run with the TypeScript the SDK installed. Written by node, which gets the paths in the platform's own
# form (Git bash's /d/a/... is not one on Windows) and escapes them for JSON.
if [ ! -f "$sdk/node_modules/typescript/bin/tsc" ]; then
	echo "ci: $sdk has no TypeScript (run tools/fetch-sdk.sh)" >&2
	exit 2
fi
node -e 'const [b, s, h] = process.argv.slice(1), p = require("path"), fs = require("fs");
const base = p.join(s, "types/tsconfig.json");
fs.writeFileSync(p.join(b, "tsconfig.json"), JSON.stringify({ extends: base, include: [p.join(h, "ts")] }, null, 2));
fs.writeFileSync(p.join(b, "tsconfig.test.json"), JSON.stringify({ extends: base,
  compilerOptions: { module: "ES2022", target: "ES2022" },
  include: [p.join(h, "test/cli"), p.join(h, "test/parity"), p.join(h, "types")] }, null, 2));' "$build" "$sdk" "$here"
node "$sdk/node_modules/typescript/bin/tsc" -p "$build/tsconfig.json" || fail "the typecheck of ts/"
node "$sdk/node_modules/typescript/bin/tsc" -p "$build/tsconfig.test.json" || fail "the typecheck of the tests"
echo "ci: typecheck passed (ts/, test/cli, test/parity)"
# No em dash in the repo's own text (its AGENTS.md rule), held on every leg: every file outside .git, the SDK, the
# build folders and what the CLI writes beside the tests.
node -e 'const fs = require("fs"), p = require("path"), root = process.argv[1], bad = [];
const skip = (n) => [".git", ".retroplug-sdk", "node_modules", "sdk", ".rp-test-build"].includes(n) || /^build/.test(n);
const walk = (d) => {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const f = p.join(d, e.name);
    if (skip(e.name)) continue;
    if (e.isDirectory()) walk(f);
    else fs.readFileSync(f, "utf8").split("\n").forEach((l, i) => l.includes("\u2014") && bad.push(`${f}:${i + 1}`));
  }
};
walk(root);
if (bad.length) { console.error(bad.join("\n")); process.exit(1); }' "$here" || fail "an em dash in the repo's text"
echo "ci: no em dash in the repo's text"

args=(-S "$here" -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Release "-DRetroPlugSDK_DIR=$sdk/cmake")
if [ "$platform" = macos-universal ]; then args+=("-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64"); fi
cmake "${args[@]}" || fail "the configure"
jobs="${NUMBER_OF_PROCESSORS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu)}"
cmake --build "$build" --target "retroplug-$id-pack" -j "$jobs" || fail "the pack's build"

pack="$build/packs/$id/$version"
node -e '
const h = Object.keys(require(process.argv[1]).halves).sort().join(",");
if (h !== "app,cli,protocol,ui,views") { console.error("halves are " + h); process.exit(1); }' "$pack/pack.json" ||
	fail "pack.json's halves are not app, cli, protocol, ui and views"
cmp -s "$here/LICENSE" "$pack/LICENSE" || fail "the pack's LICENSE was not staged"
# What the halves import and what they bundle: the host's kit jobs, kit chain and N8 bridge are imported (the modules
# the host provides a pack); dsp's packing and tracker's NES font are bundled; the protocol half is import-free and
# registers its one node.
holds() { grep -Eq "$2" "$pack/js/$1" || fail "js/$1 does not hold $3"; }
lacks() { if grep -Eq "$2" "$pack/js/$1"; then fail "js/$1 holds $3"; fi; }
holds app.js 'from ?"@retroplug/dsp/kitJobs"' "an import of @retroplug/dsp/kitJobs"
holds app.js 'from ?"@retroplug/dsp/chain"' "an import of @retroplug/dsp/chain"
lacks app.js 'from ?"@retroplug/dsp/pack"' "an import of @retroplug/dsp/pack (the halves bundle it)"
lacks app.js 'from ?"@retroplug/tracker/nes/font"' "an import of @retroplug/tracker/nes/font (the halves bundle it)"
holds cli.js 'from ?"@retroplug/n8/bridge"' "an import of @retroplug/n8/bridge"
lacks protocol.js '(^|[^A-Za-z_])import[ {"(]' "an import"
holds protocol.js 'rp\.risa\.sync' "the node type rp.risa.sync"
echo "ci: the halves and the LICENSE are staged, and the halves import what the host provides"

mesen="${RETROPLUG_MESEN_PACK:-}"
if [ -z "$mesen" ]; then
	"$here/tools/fetch-mesen.sh" "$build/mesen" "$platform"
	mesen="$build/mesen/$(json "$here/mesen.json" version)"
fi
mesen="$(cd "$mesen" && pwd)"
echo "ci: Mesen $(json "$mesen/pack.json" version) from $mesen"

exe=""
if [ "$platform" = windows-x64 ]; then exe=".exe"; fi
# The CLI runs from the repo's root (a test reads pack.json, package.json and its records there) with Mesen and the
# built version folder as its packs and nothing of the user's: no packs beside the CLI, an empty installed-packs root,
# no settings.
home="$build/cli-home"
rm -rf "$home"
mkdir -p "$home"
cd "$here"
clirun() {
	RETROPLUG_NO_BUNDLED_PACKS=1 RETROPLUG_PACKS_DIR="$home/packs" RETROPLUG_PACKS_CACHE_DIR="$home/packs-cache" \
		RETROPLUG_USER_CONFIG_DIR="$home/config" "$sdk/bin/retroplug-cli$exe" --pack "$mesen" --pack "$pack" "$@"
}
list="$(clirun pack list --json)" || fail "pack list"
for want in mesen "$id"; do
	echo "$list" | tr -d ' \n' | grep -Eq "\"id\":\"$want\"[^}]*\"status\":\"loaded\"" ||
		fail "pack list does not show $want as loaded: $list"
done
# counted <log> <dir> <skips>: the run's PASS line names every *.test.ts file of <dir>, counted from the tree now (so a
# file the runner stopped discovering fails, and a new test needs no edit here), with the skip budget's total when a
# budget applies (the public run) and nothing after "ok" otherwise (the full run).
counted() {
	local n want k=0 a
	n="$(find "$here/$2" -maxdepth 1 -name '*.test.ts' | wc -l | tr -d ' ')"
	want="PASS: $n/$n test file(s) ok"
	for a in ${3:-}; do k=$((k + ${a#*=})); done
	if [ -n "${3:-}" ]; then want="$want, $k case(s) skipped"; fi
	tr -d '\r' <"$1" | grep -Fxq "$want" ||
		fail "$2's run did not report \"$want\" (a test file not discovered, or one skipping off its budget)"
}
clirun test test/cli --out "$build/cli-test" --fail-on-skip ${allow[@]+"${allow[@]}"} ${res[@]+"${res[@]}"} 2>&1 |
	tee "$build/cli-test.log" || fail "the CLI tests"
counted "$build/cli-test.log" test/cli "${allow[@]+$CLI_SKIPS}"
# The goldens hash exact output, so their cores power on in a fixed state: the CLI hands every file its parent's
# environment, so the variable is set for this whole invocation.
RETROPLUG_DETERMINISTIC=1 clirun test test/parity --out "$build/parity-test" --fail-on-skip \
	${pallow[@]+"${pallow[@]}"} ${res[@]+"${res[@]}"} 2>&1 | tee "$build/parity-test.log" ||
	fail "the goldens (test/parity)"
counted "$build/parity-test.log" test/parity "${pallow[@]+$PARITY_SKIPS}"

# Last, so the archive holds what was tested.
cmake "-DDIR=$pack" "-DOUT=$build/packs/$id-$version.rppack" -P "$sdk/cmake/pack-archive.cmake" || fail "the archive"
entries="$(cmake -E tar tf "$build/packs/$id-$version.rppack")"
for entry in pack.json LICENSE js/app.js js/cli.js js/protocol.js js/ui.js js/views.js; do
	echo "$entries" | grep -Fxq "$entry" || fail "the archive does not list $entry"
done
echo "ci: passed ($platform)"
