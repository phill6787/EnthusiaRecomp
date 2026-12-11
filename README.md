# EnthusiaRecomp

Static recompilation of **Enthusia Professional Racing** (SLUS_209.67, PS2)
using the [PS2Recomp](https://github.com/ran-j/PS2Recomp) framework. Recompiled
MIPS R5900 code runs natively on Windows; a software GS backend renders
frames (a null backend is the default — see below).

> **Status:** boots through BIOS/IOP init into menus and attract mode.
> The EE→VIF1→VU1→XGKICK→GIF→GS rendering path is live — the software GS
> rasterizer processes ~6000 triangle-strip prims/s. Known bug: car/track
> 3D geometry is submitted but not visibly drawn (car-preview shows flat
> untextured blocks that degrade over time) — see `CHANGES.md` Phase 4.
> Long-term goal is a native renderer fed by intercepted VU1/GIF data
> instead of the software GS.

## Layout

```
src/            entry point, game overrides, custom stubs
include/        project headers
config/         enthusia_config.toml (recompiler config), ghidra.toml
scripts/        build.bat / build.sh / build-Enthusia-tools.bat
docs/           BUILD_WORKFLOW.md
PLAN.md         roadmap to a native renderer (replaces software GS)
CHANGES.md      running log of all modifications and findings
UPLOAD_NOTES.md what must not be pushed to GitHub
tools/PS2Recomp submodule — fork of ran-j/PS2Recomp (branch enthusia-recomp)
tools/analysis  GIF/.map/.vgs decode scripts
game/           NOT in git — disc files go here (D000.BIN, D001.BIN, SLUS_209.67)
```

## Build

Prereqs (all local, not in git): PS2Recomp submodule built, llvm-mingw
toolchain at `tools/llvm-mingw`, game files in `game/ENTHUSIA/`.

```bat
scripts\build-Enthusia-tools.bat   REM one-time: builds ps2_analyzer/ps2_recomp
scripts\build.bat                  REM recompile ELF + build enthusia_entry.exe
```

Outputs: `build\enthusia_entry.exe`, `output\recompiled\` (generated C++).

Run from the repo root: `build\enthusia_entry.exe`

### Runtime notes

- `tools/PS2Recomp` is a submodule fork; our mods are on branch
  `enthusia-recomp`. See `UPLOAD_NOTES.md` before pushing.
- The game loads data through `sceCdRead` against pseudo-LBNs backed by
  `game/ENTHUSIA/D000.BIN`/`D001.BIN`. If `game/ENTHUSIA/output\manifest.csv`
  exists, reads that fit inside an extracted member are served from the
  extracted files instead (see `CHANGES.md`).
- Graphics: `PS2X_GS_BACKEND=cpu` enables the software rasterizer;
  default is the null backend (no pixels).

## Dump/diagnostic flags

All capture paths are **off unless the env var is set**: `PS2X_GIF_DUMP`,
`PS2X_VU1_DUMP`, `PS2X_FRAME_DUMP`, `PS2X_VRAM_DUMP`, `PS2X_MEMDUMP`,
`PS2X_MPEG_DUMP`, `PS2X_VIF1_DUMP`, `PS2X_AUDIO_CAPTURE`, `PS2X_VU_TRACE`,
`PS2X_IRQ_TRACE`, `PS2X_LOADER_WATCH`, `PS2X_PC_WATCH`, `PS2X_SIF_TRACE`,
`PS2X_RPC_TRACE`, `PS2X_SEMA_TRACE`, `PS2X_PERF_LOG`, `PS2X_PAD_LOG`.
`PS2X_VU1_DUMP` writes 16 KB per XGKICK — it produced 5.8 GB in one run;
do not set it casually.

## Legal

No game files are included or distributed. Enthusia Professional Racing
and PlayStation 2 are trademarks of Konami / Sony.
