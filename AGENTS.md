# Agent guide: risa's RetroPlug pack

Rules only. How packs load, the hosts and the test tiers are RetroPlug's docs
(https://github.com/tommitytom/RetroPlug, `spec/`); this repo builds on its own against RetroPlug's pack SDK (README,
How it builds), and retroplug-packs' `packs-ci` builds it too, at its default branch (or a `source_refs` ref) against a
chosen RetroPlug commit's SDK.

## Workflow

- **Don't push or open PRs without an explicit ask**, and commits carry no `Co-Authored-By` trailer and no attribution.
- **`sdk.json` pins the RetroPlug commit whose CI built the SDK this repo builds against**: bump it deliberately, only
  to a commit with a green `build.yml` run (its artifacts last 90 days; an expired pin is re-run there or bumped),
  and only after the full run (README, The tests) passes against that SDK and the pinned Mesen: the ROM-gated cases
  and goldens run nowhere else, since retroplug-packs' `packs-ci` runs only the public ones.
  **`mesen.json` pins the Mesen release the tests run on**, with the index's four SHA-256s; bump both together.
- **`tools/ci.sh` is what CI runs**; run it before pushing, and the full run (README, The tests) before a release.
- **A published version never changes and `pack.json`'s `source` never changes**: a fix is a new version, released
  from a `v<version>` tag and added to the pack index.
- **Comments never say "step N" or "Task N"**, wrap at 120 columns, and never use the em dash character. No Python.

## risa's data

- **Nothing of risa itself is committed here, ever**: no ROM, save, kit, font, theme or source file of risa's, no byte
  copied out of one, and no song name a risa save holds, in a file, a commit message or a release note. A case that
  needs one reads it from the local resources tree at run time and states no song name (it reads one from the file);
  a fixture's own file name in a path is the one exception. `.gitignore` refuses risa's file types. Before a push, a
  change is checked against the local tree's song names and files (a check that cannot live here, since it would have
  to name them).
- **Every image and save a public case uses is built in code** (`test/cli/fixtures.ts`, `test/cli/saves.ts`), with
  invented song names. A value measured on risa's real files (a render length, a hash) may be a literal in a gated
  case.
- **The code ported from risa's own tools and source** (the save codec, `ts/runtime/symbols.generated.ts`, the ROM
  layout constants) is here with the permission of risa's author.

## The pack

- **TypeScript only**: the app, ui, views, cli and protocol halves import only RetroPlug's contract modules
  (`retroplug.requires`: core, dsp, n8, tracker, ui) and zod; its node types are `rp.risa.*`. `tools/ci.sh` holds which
  host modules the halves import and which they bundle.
- **`pack.json`'s cart rule is held to `isRisaRomHeader` by `test/cli/rom-rules.test.ts`**: change them together.
- **`ts/runtime/symbols.generated.ts` is `tools/gen-symbols.mjs`'s**: never hand-edit an address; a new risa version's
  are certified on its released ROM (`test/cli/layout-230.test.ts`), in the full run.

## The tests

- **`test/cli` and `test/parity` are flat and hold their helpers beside the tests**: `retroplug-cli test` strips only
  the folder's own files, so a relative import is `./name.js` and a helper never lives in a subfolder.
- **A test imports only the SDK** (`retroplug-cli`, `pack:risa/*`) and its flat siblings: no `@retroplug/*`, no path
  into RetroPlug's tree. `tools/ci.sh` typechecks both folders against the SDK.
- **risa's own files come from `-- --resources <dir>`**, through `test/cli/rig.ts`'s `resource()`, `releasedRom()` and
  `oracleFile()` (or `test/parity/resources.ts`), which skip, counted, without it. A new such case raises its file's
  count in `tools/ci.sh` (`CLI_SKIPS`, `PARITY_SKIPS`) in the same commit; no other skip is allowed. Every system a
  case builds is removed once its state is read.
- **A test that waits on a child or on real time calls `keepAlive()` first** (the helpers do): otherwise the CLI's
  bounded pump ends its session after about 10 s ("session did not complete"), which a slow host reaches.
- **A golden mismatch is a real change to the audio, never noise.** `test/parity` runs as its own invocation with
  `RETROPLUG_DETERMINISTIC=1`. The goldens are `linux-x64-gnu13`'s bytes: under `RP_PARITY_REQUIRE_TARGET=1`,
  `RP_RENDER_GOLDEN_REQUIRE_TARGET=1` and `RP_KIT_GOLDEN_REQUIRE_TARGET=1` (the linux-x64 leg here, and
  retroplug-packs' `packs-ci`) every case must match on target; elsewhere a case must agree with itself. The ROM-gated
  goldens run only in the full run, on that target. A change of this repo's own that moves a golden re-records it on the
  target in the same commit.
- **The goldens ride RetroPlug's CLI and Mesen.** A RetroPlug or Mesen change that moves them is re-recorded on a branch
  here against the SDK (and the Mesen) built from that change, in the full run; retroplug-packs' `packs-ci`, dispatched
  against that RetroPlug commit with `source_refs` naming the branch (`risa=<branch>`), proves the public ones; once
  RetroPlug's run is green and a Mesen release carries any Mesen change, the branch bumps `sdk.json` (and `mesen.json`)
  and merges to `main`. `main` never holds a golden no run has proved.
