# PLAN — path to a native renderer

Goal: replace the software GS rasterizer (and eventually the VU1
interpreter bottleneck) with native code paths, so Enthusia runs at
playable speed with correct graphics — the same end state as the
GT4/Crash static-recomp ports.

## Where we are

- EE MIPS code: **already native** — `ps2_recomp` emits ~10k C++ files,
  compiled by clang/llvm-mingw. This part is done.
- IOP: emulated in-process (`ps2xIOP`).
- VU0/VU1 microcode: **interpreted** (`ps2_vu1_core.cpp` etc.).
- GS: `GSNullBackend` (default, discards pixels) or `GSCpuBackend`
  (software rasterizer, `PS2X_GS_BACKEND=cpu`).
- GIF path is live: EE→VIF1→(VU1 XGKICK | direct Path2)→GIF→GS frontend.
  The 16 KB XGKICK abort fix unblocked VU1 packet flow; `[gsstats]`
  shows ~6000 tristrip prims/s reaching the rasterizer.

So "native recomp" here really means two things, in order of payoff:

1. **Native GS backend** — decode GIFtags/primitives once and draw with
   a hardware API instead of per-pixel CPU rasterization.
2. **VU1 acceleration** — only if profiling shows the interpreter is
   the bottleneck after (1).

## Phase 0 — Correctness first (blocking everything else)

Do not build the native backend on top of broken GS state.

- [ ] Fix car-preview bug: geometry is submitted (tristrip count grows)
      but the car isn't visibly drawn; screen degrades to flat blocks
      over time. Suspects: remaining rare XGKICK failures
      (`tag exceeds cap`, `no EOP within transfer cap`), GS register
      drift (TEST/FRAME), VRAM/CLUT overwrites. Tooling exists:
      `PS2X_VRAM_DUMP`, `PS2X_FRAME_DUMP`, `PS2X_GS_STATS`,
      `PS2X_VU_TRACE`, `PS2X_VU_CALLTRACE`.
- [ ] Verify a full race renders correctly (not just menus/attract).
- [ ] Confirm which GIF path carries geometry (earlier capture said
      Path2/VIF1→GIF; the XGKICK fix suggests Path1 also matters —
      re-verify with dumps).

## Phase 1 — Measure

- [ ] `PS2X_PROFILE=1` runs in menus, attract mode, and (once Phase 0
      lands) in-race. Record fps and where cycles go: EE scheduler,
      VU1 interpreter, gsdraw raster, VIF/GIF parsing.
- [ ] Decision gate: if gsdraw dominates → Phase 2 is mandatory.
      If VU1 dominates even with GS off (`PS2X_GS_BACKEND` unset) →
      Phase 3 moves up.

## Phase 2 — Native GS backend (main effort)

Implement a third backend behind the existing `gs_backend` interface
(`gs_frontend.cpp` already decodes every GIFtag/register write — the
native backend consumes that stream, not raw packets).

- [ ] Pick API: **raylib is already linked** — simplest path for
      sprites/textured tris; D3D11/Vulkan if we need render-to-texture
      control. Decide after checking what the GS actually needs
      (FRAME/FBMASK buffer swaps ⇒ needs an FBO or surface ping-pong).
- [ ] Primitive coverage: sprite (type 6 — UI), triangle/strip/fan
      (types 2/3/4 — world geometry), point/line if used.
- [ ] Texture pipeline: PSMT8/16/32 + CLUT uploads → GPU textures;
      handle TBP/PSM/TCC/TFX register state; CSM1/CSM2 CLUT.
- [ ] Frame semantics: FRAME register (FBRPTR/FBBP/FBW/PSSM/FPSM),
      scissor, ZBUF, TEST (alpha/depth/pbe), COLCLAMP.
- [ ] Reference: `test/study-gt4`, `test/Study-Crash-Windows-port` —
      both solve exactly this problem (GS→native draw translation).
      Mine their gsdraw/backend structure; do not copy code blindly,
      licenses differ.
- [ ] Milestone A: menus + car select at 60 fps.
- [ ] Milestone B: one track in-race at 60 fps.

Fallback if the native backend stalls: optimize `GSCpuBackend`
(SIMD rasterizer, tile-based multithreading) — buys maybe 2–4×, not
10×, but de-risks the port.

## Phase 3 — VU1 acceleration (only if Phase 1 says so)

- [ ] Profile-guided: keep the interpreter, JIT or statically recompile
      only the microprograms that show up hot (car/track skinning vs
      UI). Most ports leave VU interpretation in place and it is fine.

## Phase 4 — Services needed for actual gameplay

Rendering is necessary but not sufficient:

- [ ] Pad input → `ps2xIOP` pad module (vJoy was mentioned earlier —
      verify real input path works).
- [ ] CDVD streaming: music/voice ADPCM, streaming reads timing.
- [ ] Memcard (saves), timers, DMA completion semantics.
- [ ] Audio output path (ADPCM → speakers).

## Phase 5 — Polish

- [ ] Widescreen/resize handling, vsync correctness.
- [ ] Determinism check: same inputs → same frames (desync hunting is
      much easier once fps is real).
- [ ] README "Status" update + demo capture.

## Risks / open questions

- The progressive-blackening bug may be GS-state corruption that would
  silently carry into a native backend — Phase 0 is not optional.
- Enthusia may use GS features the simple backends skip (framebuffer
  effects, channel shuffle). The CPU backend already handles whatever
  it handles; diff its register-write coverage against the GS spec
  early.
- Path1 vs Path2: if some geometry bypasses the GIF frontend entirely,
  the native backend must tap both.
