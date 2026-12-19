# RetroPlug risa pack

RetroPlug's pack for risa, a music tracker for the NES (MMC5, with a battery): its songs and battery in RetroPlug's
Songs menu, its themes, fonts and DMC sample kits in the Assets menus (patched into the ROM in memory, or into the file
with Patch ROM), DAW transport sync over the emulated EverDrive N8's FIFO for a build that carries risa's host-sync
marker (the `risa-sync` role, node `rp.risa.sync`), a debug readout over its tile, the `risa-rom` and `n8-sync`
command-line tools, and the ROM rule RetroPlug matches a risa ROM by, so it offers this pack when one is opened. It is
a downloadable pack of [RetroPlug](https://github.com/tommitytom/RetroPlug), TypeScript only, and needs the Mesen pack
for the NES.

> RetroPlug's pack support (the pack index, Mesen as a pack, this pack) is in RetroPlug's development branch and not
> in a RetroPlug release yet.

## Install

`retroplug-cli pack install risa` installs it with Mesen; in RetroPlug, opening a risa ROM offers it (the system menu's
Suggested Pack row). **risa itself is not included**: this repo, its releases and the pack carry no risa ROM, save,
kit, font, theme or source file. Get risa from risa's own releases.

## Licence

MIT (`LICENSE`). The pack's save codec, its ROM layout constants and its RAM symbols are ported from risa's own tools
and source, and are used with the permission of risa's author.

## risa's data

Nothing of risa itself is in this repo, its history or its releases: every risa image and save a public test uses is
built in code (`test/cli/fixtures.ts`, `test/cli/saves.ts`: synthetic images, and saves the pack's own codec writes,
with invented song names). The cases that need risa itself (its released ROMs, its demo songs as batteries, and the
saves its own tools wrote, which some cases hold the codec to byte for byte) read them from a local resources tree
that is in no repo: `<dir>/roms/risa/risa-v<version>/risa-<version>-{pal,ntsc}.nes` (risa's releases as published),
batteries beside them, and `<dir>/roms/risa/fixtures/` (the saves and the goldens recorded from them).

## How it builds

`tools/fetch-sdk.sh .retroplug-sdk` fetches the RetroPlug pack SDK `sdk.json` pins (`gh` signed in; or
`RETROPLUG_SDK_ARCHIVE=<archive>` for a local one), then `tools/ci.sh .retroplug-sdk build-ci` does what CI does: the
typecheck of `ts/` and of the tests, the pack and what its halves import, the CLI tests and the goldens on the Mesen
release `mesen.json` pins (`tools/fetch-mesen.sh`; `RETROPLUG_MESEN_PACK=<folder>` tests on another Mesen), and
`build-ci/packs/risa-<version>.rppack`. It needs CMake 3.27+, Ninja, Node 22, curl and a C and C++ compiler (the
SDK's CMake config wants one, though the pack compiles nothing; on Windows run it from the MSVC environment).

## The pins

- `sdk.json`: `{ repo, commit }`, a RetroPlug commit whose `build.yml` run is green; its SDK artifacts last 90 days.
- `mesen.json`: `{ repo, version, sha256: { <platform>: <hex> } }`, a Mesen release and the SHA-256 of each platform's
  archive (the pack index's values). A pack loads only at exactly RetroPlug's API level, so an SDK past the pinned
  Mesen's level waits for a Mesen release at the new level.

retroplug-packs' `packs-ci` builds this repo (its default branch, or the ref a dispatch's `source_refs` names) against
a chosen RetroPlug commit's SDK and the Mesen it builds in the same run; it runs the public cases only, so the full run
below is what holds the ROM-gated ones before `sdk.json` moves.

## The tests

`test/cli` holds the CLI tests (43 files), `test/parity` the goldens (4: the `risa` and `blocks-tiny-risa` sync parity
groups, in `baseline/`; the render baseline and the kit parity, in `golden/`). They import only the SDK
(`retroplug-cli`, `pack:risa/*`) and their flat siblings, and run from this repo's root. Without a resources tree the
cases that need one skip, and `tools/ci.sh` allows each such file exactly its count (`CLI_SKIPS`, `PARITY_SKIPS`), so
CI runs the public set and any other skip fails, and each run must report every `*.test.ts` file of its folder. The
full run hands the tree over and allows no skip; it is a Linux run (`tools/ci.sh` hands the CLI the tree's path as the shell spells it, which a Windows CLI cannot read):

    RISA_RESOURCES=<dir> tools/ci.sh .retroplug-sdk build-ci-full

or, by hand:

    retroplug-cli --pack <mesen folder> --pack <built pack folder> test test/cli --fail-on-skip -- --resources <dir>
    RETROPLUG_DETERMINISTIC=1 retroplug-cli --pack <mesen folder> --pack <built pack folder> \
        test test/parity --fail-on-skip -- --resources <dir>

The goldens are one target's bytes (`linux-x64-gnu13`): elsewhere a case must agree with itself, and with
`RP_PARITY_REQUIRE_TARGET=1`, `RP_RENDER_GOLDEN_REQUIRE_TARGET=1` and `RP_KIT_GOLDEN_REQUIRE_TARGET=1` (the linux-x64
CI leg) every case must match on target. The parity groups and the render baseline's renders need the resources tree,
so no CI checks them: the full run on `linux-x64-gnu13` does, before a release and whenever RetroPlug or Mesen changes
NES audio. A mismatch is a real change to the audio, never noise; an intentional one re-records on the target with
`RP_PARITY_UPDATE=1` or `RP_RENDER_GOLDEN_UPDATE=1`.

## Cutting a release

Bump `version` in `pack.json` and `package.json`, run the full set on `linux-x64-gnu13` with the three
`REQUIRE_TARGET` variables, merge to `main`, tag `v<version>` on `main` and push the tag. Every leg checks the tag
against `pack.json`; the `release` job publishes the linux-x64 leg's `risa-<version>.rppack` (one archive serves every
platform) with the licence, API level, SDK commit, Mesen version and SHA-256 in the notes. Then a pull request to
[the pack index](https://github.com/tommitytom/retroplug-packs) adds the version (`node tools/fields.mjs <archive>`,
run in the index repo, prints its fields).

## The symbols

`ts/runtime/symbols.generated.ts` holds the work-RAM addresses of each risa version, written by `tools/gen-symbols.mjs`
from a built risa source tree's label files (its header says how). A local build is not byte-identical to the released
ROM, so a new version's addresses are certified on the released ROM by `test/cli/layout-230.test.ts` (and
`layout-220.test.ts` proves an alias), in the full run.

## Where it came from

RetroPlug's `packages/risa`, moved here at RetroPlug commit `3612d07e04cb2605f79c9718e8a78dd0632c4a8a`; its history
before that is RetroPlug's.
