# GitHub upload notes

## Never upload (gitignored)

- `game/` — Enthusia disc image files (D000.BIN, D001.BIN, ELF, IRX).
  Copyrighted game assets.
- `game/ENTHUSIA/output/` — extracted game files + `manifest.csv`.
- `logs/` — run logs and multi-GB GIF/VU1/frame dumps.
- `build/`, `output/`, `config/output/`, `tools/PS2Recomp/out/` — build output.
- `tools/llvm-mingw/`, `tools/bin/` — local toolchains.
- `test/` — third-party reference projects (study-gt4,
  Study-Crash-Windows-port, ps2sdk).
- `tools/EnthusiaVolumeFS-master/` + `.zip` — Nenkai's extractor (their repo).
- `tools/analysis/EnthusiaPK.bt` — Nenkai's 010 template (their repo).
- `tools/ps2recompExes/` — prebuilt binaries.

## Submodule caveat

`tools/PS2Recomp` is a fork of `github.com/ran-j/PS2Recomp`. Our changes
are committed locally on branch `enthusia-recomp` (commit `a96bafb`).
To make the outer repo cloneable with our runtime changes:

1. Push the `enthusia-recomp` branch to your own fork of PS2Recomp.
2. Update `.gitmodules` `url` to your fork.
3. `git submodule update --remote` / push the gitlink.

Until then, clones get upstream PS2Recomp without the Enthusia mods.

## Safe to upload

`src/`, `include/`, `scripts/`, `docs/`, `config/*.toml`, `CMakeLists.txt`,
`CHANGES.md`, `PLAN.md`, `README.md`, `tools/analysis/*.py|*.c`,
`tools/PS2Recomp` (as submodule pointer only).
- `tools/ghidra_11.3.2_PUBLIC/` — Ghidra 11.3.2 install (~765 MB toolchain).
- `tools/ghidra_proj/` — local Ghidra project (~126 MB, binary .gbf files).
