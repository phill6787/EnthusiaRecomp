# Build workflow — EnthusiaRecomp

How `enthusia_entry.exe` is actually produced. All paths are relative to
the repo root — clone anywhere and the scripts work.

## The pipeline (three stages)


Stage 1 builds **our fork** of PS2Recomp — the `tools/PS2Recomp`
submodule on branch `enthusia-recomp`, which carries all the runtime
mods (IOP subsystem, CD member-map VFS, GS backends, VU1 fixes). Do not
substitute an upstream PS2Recomp checkout; the game will not boot
correctly without these changes (see `UPLOAD_NOTES.md`).

## One-time setup

1. `git submodule update --init` — fetches `tools/PS2Recomp`.
2. `tools/llvm-mingw/` — llvm-mingw toolchain (gitignored; any recent
   llvm-mingw release works, or let CMake auto-detect clang/gcc).
3. `game/` — `SLUS_209.67` (ELF), `D000.BIN` (TOC), `D001.BIN` (data
   archive). All gitignored; supply your own legally-obtained copy.
4. A CMake generator: the scripts auto-detect **ninja** if it is on PATH
   (any ninja works — msys2/mingw, esp-idf, `winget install
   Ninja-build.Ninja`, or `pip install ninja`), otherwise they fall back
   to **mingw32-make** (ships with msys2/mingw-w64). You do not need to
   install ninja specifically.

## Build the tools (once, or after pulling submodule changes)

```bat
scripts\build-Enthusia-tools.bat
```

Configures `tools/PS2Recomp` with CMake and builds the `ps2_analyzer`
and `ps2_recomp` executables, then copies them (plus any needed
llvm-mingw runtime DLLs) to `tools\ps2recompExes\`. `--clean` wipes the
build dir first; `--jobs N` sets parallelism (default 4).

This also builds `ps2_runtime` — the static lib the game links against —
inside `tools\PS2Recomp\out\build`.

## Build the game

```bat
scripts\build.bat            REM full pipeline: analyze → recompile → compile
scripts\build.bat --run      REM ...then launch the game
```

- `ps2_analyzer` runs on the ELF + `config\enthusia_config.toml`.
- `ps2_recomp` emits ~10k C++ files into `output\recompiled\`.
- CMake then configures `build\` (first run picks a generator — ninja or
  mingw32-make — and caches it) and builds `build\enthusia_entry.exe`.

Re-running `build.bat` re-runs the recompiler every time. For iteration
on runtime code you almost never need that — see below.

## Incremental rebuilds (the common case)

Everything is generator-agnostic — `cmake --build` works whether the
generator is Ninja or MinGW Makefiles:

```bat
cmake --build build --parallel 4            REM relink enthusia_entry.exe
```

Runtime-only changes (anything under `tools/PS2Recomp/ps2xRuntime` or
`ps2xIOP`) only need the runtime lib rebuilt, then a relink:

```bat
cmake --build tools\PS2Recomp\out\build --target ps2_runtime --parallel 4
cmake --build build --parallel 4
```

Game-code changes (recompiled C++ under `output\recompiled\`) rebuild via
`cmake --build build --parallel N` — no recompile step needed unless the
ELF or `config\enthusia_config.toml` changed.

`BUILD_JOBS=1` is the safe default for 16 GB machines — each clang
compile of a recompiled file can peak at 1–3 GB.

## Gotchas

- **ccache**: keep `tools\bin\ccache.exe` on PATH. If `.ninja_log` is
  invalidated ("build log version too old"), ninja rebuilds all ~10k
  objects; ccache makes that survivable.
- **CMake re-configure offline**: pass `-DFETCHCONTENT_FULLY_DISCONNECTED=ON`
  if configure tries (and fails) to re-download imgui_colortextedit /
  ffmpeg dependencies.
- **No cdImage**: all disc reads go through pseudo-LBNs backed by
  `game\ENTHUSIA\D000.BIN`/`D001.BIN`; unresolved reads return zeros.
- **Extracted-file VFS**: opt-in via `PS2X_CD_MEMBERS=1`; serves reads
  from `game\ENTHUSIA\output\<path>` using `manifest.csv` (see
  `CHANGES.md`).

## Running

```powershell
$env:PS2X_GS_BACKEND="cpu"     # software rasterizer (default backend draws nothing)
.\build\enthusia_entry.exe
```

Set diagnostic env vars only when needed — see README.md for the full
list. All dumps are off by default. Note: in PowerShell use
`$env:VAR="1"`; `set VAR=1` is cmd syntax and silently does nothing.

## Reference

For the recompiler pipeline internals (analyzer → Ghidra export →
ps2_recomp → link), see the PS2Recomp docs inside the submodule.
