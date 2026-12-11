# Changes

## 2026-12-06

### Study: Crash Windows port
- Added a `plan.md` study of `test/Study-Crash-Windows-port` covering fonts
  (GS PSMT4/8 + CLUT, alpha 0x80, nearest text sampling), audio (real
  LIBSD/STREAM IRX + register-level SPU2 vs our libsd heuristic + VAG decode),
  input (libpad semantics vs our `scePad*` HLE), and a library comparison
  table with a priority order.
- Conclusion recorded: our pad path already exists, so "no controls" is more
  likely the blank-frame/stuck-init problem or the game reading the lgDev wheel
  for gameplay; font work should start with a GS TEX0/TEXA/CLUT trace.

### Wheel RPC emulation
- Added an EE-side emulation of the lgDev RPC server in
  `ps2xRuntime/src/lib/Kernel/Syscalls/RPC.cpp` (SID `0x046D046D`).
  Calls are intercepted in `SifCallRpc` before the generic IOP transport and
  answered directly into the receive buffer.
- Command set derived from the game's `lgDev*` wrappers and `LGDEVW.IRX`:
  `0x0C` version (`0x010B2400` at `+4`), `0x12` no-op, `1` enumerate
  (one wheel, type `2` at descriptor `+0x0C`), `2` open (handle `0`),
  `5`/`7` config, `6`/`14` reads (24-byte records at `+0x70`).
- Added `runtime/ps2_wheel.h` and `PS2ReadLgdevRecord()` in `ps2_pad.cpp`,
  mapping the host raylib gamepad (wheel axes/pedals) plus keyboard fallback
  into the 24-byte record: `+0x00` status, `+0x02` steering, `+0x0E`
  accelerator, `+0x10` brake, `+0x12` buttons (best effort).
- Force feedback is not implemented yet.

### IOP `thfpool`
- Added fixed-block pool emulation in `ps2xIOP`:
  - `4` (`sceThfPoolCreate`) allocates the pool and returns a nonzero handle.
  - `5` (`sceThfPoolDelete`) frees the pool.
  - `7` (`sceThfPoolAlloc`) returns a block from the free list.
  - `9` (`sceThfPoolFree`) returns a block to the free list.
- Routed `thfpool` imports in `iop_emulator.cpp`.

This replaces the previous behaviour where `thfpool:4/5/7/9` were unhandled and
returned `0`, which made `LGDEVW.IRX` treat pool creation as a failure and skip
its RPC server registration.

### IOP `usbd`
- `sceUsbdRegisterLdd`/`sceUsbdUnregisterLdd` now return success in the
  emulator. The emulated USB controller never reports a device, which made the
  real `USBD.IRX` reject LGDEVW's driver registration; LGDEVW then destroyed
  its threads and never registered SID `0x046D046D`.
- `LGDEVW.IRX` now publishes its RPC server and `sceSifBindRpc(0x046D046D)`
  returns a non-null server.

### Wheel init
- `lgDevInit` (`0x002E3C78`) is no longer bypassed by default.
- The bypass remains available with `ENTHUSIA_SKIP_WHEEL_INIT=1`.

### Command line
- Added `-h/--help`, `-v/--version`, `-e/--elf <path>`,
  `-g/--game-dir <dir>` and `--` end-of-options handling.
- Unknown options now produce a clear error instead of being treated as an
  ELF path.
- Removed the `./` from the "game/" hint text.

### Documentation
- Added `plan.md` and this `changes.md`.

## 2026-12-07

### MPEG / intro
- Enabled FFmpeg in the runtime build (`-DPS2X_ENABLE_FFMPEG=ON`), linked the
  import libraries and staged the 34 MB DLL set (incl. `jxl`, `libwebp*`,
  `zlib1`, `brotli*`) next to `enthusia_entry.exe`.
- MPEG-2 decoding confirmed: `avcodec_find_decoder` logs `mpeg2video`,
  `147` pictures decoded, `sceMpegGetPicture` returns `640x448` with PTS
  increments of `3003` (29.97 fps) and `interval=2` ticks.
- Verified decoded content is real video (`logs/mpeg2/dec_*.ppm`, max
  luminance 0 -> 67 -> 3 -> 90).
- Added `PS2X_MPEG_DUMP=<dir>`: presented frames as `mpeg_%05u.ppm` (max 200)
  and every decoder output as `dec_%05u.ppm` (max 400), written directly so
  they do not depend on the GetPicture trace.
- Added `[MPEG:GetPicture:ENTER]`, `[MPEG:GetPicture:WAITVSYNC]`,
  `[MPEG:GetPicture:FRAME]` (`pts/tick/target/interval`) and an uncapped
  `[MPEG:served]` counter (every 30).

### XGKICK / VU1
- One-lap guard in `ps2_vu1_core.cpp`: if a kick consumes `dataSize + 16` bytes
  without an EOP tag it aborts with `no EOP within one VU1 data lap` and dumps
  the first 32 bytes.
- Growable XGKICK packet (8 MB cap), 512 KB streaming flushes, one-shot
  overflow log; `[frame:upload]` capped at 128 entries.
- `PS2X_VU_TRACE=1` traces (burst 4000, then 1 in 512):
  - `[VIF1 MPG]` dest/bytes/num/code high-water
  - `[VIF1 UNPACK]` imm, qword/byte destination, TOPS-relative flag,
    BASE/OFFSET/TOPS/ITOP/DBF and written vector count
  - `[VIF1 MSCAL]`/`[VIF1 MSCNT]` start PC, TOP, `belowCodeHi`, DBF
  - `[VU1 XGKICK]` raw VI, byte offset in VU data, first 32 bytes
- Result: four one-lap failures fire at picture 14 (`source=0x0/0x80/0x1010`,
  `tagLo=0`, `copied=16400`, source bytes mostly zero), then `sceMpegGetPicture`
  stops being called while 132 pictures stay queued and `sceMpegIsEnd` is never
  called.

### Diagnostics / tooling
- `PS2X_FRAME_DUMP=<dir>`: `frame_%06llu.png` every 120 ticks (max 64) with
  `[frame:dump]` confirmation.
- `PS2X_PAD_AUTOSTART=<sec>`: START held 0.3 s every 2.5 s after the delay.
- Throttled `[sceCdRead]` tracing (first 12, then every 256th).
- `logs/rundump.ps1` gained `-AutoStart`, `-MpegDir`, `-VuTrace`, `-NoFrames`.
  Found that the always-on PNG dump (every 120 ticks) slows real time enough
  that the wall-clock autostart misses the title screen, so traced runs without
  `-NoFrames` never reach the movie.

### Study docs
- Updated `plan.md` Job 3 with the trace design, the movie-stall evidence and
  the next three steps (clean trace run, blocked-thread dump, direct-RGB
  presentation fallback).

### Unit test harness
- Fixed `ps2xTest/CMakeLists.txt` for the LLVM MinGW driver: the MINGW stack
  option is now `-Wl,--stack,8388608` (clang-23 rejected `--stack,8388608`,
  which made `ps2x_tests.exe` fail to link).
- Built `tools\PS2Recomp\out\build\ps2xTest\ps2x_tests.exe` and ran the suite:
  `523` tests, `523` passed, `0` failed (exit 0).
- Must run from `tools\PS2Recomp\out\build`; running from the `ps2xTest`
  subdirectory fails the CodeGenerator case that opens
  `ps2xRecomp/include/ps2recomp/instructions.h` relative to the CWD.
- Confirmed passing coverage for the areas being debugged: PS2VU1 40 tests
  (XGKICK to PATH1, second-kick stall, MPG decode invalidation, MSCAL+XGKICK),
  PS2Memory 72 (UNPACK TOPS/BASE/OFFSET double buffering, STCYCL/STMOD/masked
  UNPACK, VIF1 DMA DIRECT), PS2RuntimeExpansion 35 (MSCAL/MSCNT DBF/TOPS,
  `sceMpegGetPicture` waits).
- Added a "Test harness" section to `plan.md` with the build/run recipe and the
  follow-up regression tests (movie-sequence replay, real DMA chain replay).

### VIF1 image-continuation desync (fixed)
- Root cause: the GS GIF IMAGE tag is split across VIF1 DIRECT commands. The
  interpreter consumed leftover image qwords at the top of the command loop,
  so the continuation bytes were decoded as VIF opcodes. The captured chain
  showed `unknownOps=52578` and phantom `MSCAL`s at PCs such as `0x48480`.
- `ps2_vif1_interpreter.cpp`: removed top-of-loop pending consumption. The
  continuation is now only consumed inside the DIRECT/DIRECTHL payload, re-tagged
  with a synthetic IMAGE tag, with the remainder recomputed for the next DIRECT.
- Replay of the captured chain: `processed=23530928 leftover=0 unknownOps=0
  mscal=0 mscnt=0` - no dropped bytes, no unknown opcodes.
- Rewrote replay tests 2/3 to assert the captured chains never write VU1 data
  memory, never fabricate a kick-source tag, all MSCAL PCs live inside VU1 code,
  and live/replayed kick sources have no EOP within one lap.
- Updated the two `ps2_memory_tests` cases that encoded the old top-of-loop
  behaviour: image qwords now arrive in a second DIRECT, matching real VIF.
- Suite: `526` tests, `526` passed, `0` failed.
- Clean run (`logs/run.log`) after the fix: no XGKICK sentinel/flood, no
  errors, frames presented through `idx=4070 tick=4438`, `sourceFbp` alternating
  `360`/`0`.

### The `pc=ra=0x132e3c` "spin" is a vblank wait
- `0x132e3c` is the return address of `jal func_2E7F70` at `0x132e34`;
  `func_2E7F70` is `sceGsSyncV`. So `pc==ra==0x132e3c` is the main EE thread
  blocked in the HLE vblank wait, not a hang.
- The only real polling loop is `0x132db8..0x132ddc` in
  `sub_00132CD8_0x132cd8`: `lw`/`slt` then repeated `sceGsSyncPath(1,0)`,
  looping while the busy mask is nonzero (VIF0 bit8 -> 1, VIF1 bit8 -> 2,
  GIF `0x1F000003` -> 4, `0x10003020` `0xC00` -> 0x10).
- Guest progress is simply slow: host loop reached ~44k frames (~736 s) while
  the guest reached vsync 4438, i.e. ~6 guest vblanks/s. Vblank deadlines need
  `deadlineCycle <= m_eeCycle` and the host deadline, so slow EE execution
  starves vsyncs.

### Profiling and framebuffer dump
- `PS2X_PROFILE=1` (new `runtime/ps2x_profile.h`) prints one line a second:
  `ee`, `vu1`, `vif`, `gif`, `gsdraw`, `present`, each as a percentage of one
  core, plus `host_fps` and `guest_vps`. Timers nest per thread, so a MSCAL
  inside a VIF1 UNPACK counts once; worker-thread raster time accumulates, so
  `gsdraw` above 100% means that many cores are busy.
- Instrumented: EE function dispatch (`EeScheduler::run`), `VU1Interpreter::run`,
  `PS2Memory::processVIF1Data`, `GS::processGIFPacket`/`processNativePackedGIFPacket`,
  the GS raster bands (via `GSStatTimer`), and `GS::latchHostPresentationFrame`.
- `PS2X_VRAM_DUMP=<dir>` writes, at the same tick as the presented frame,
  `present_tick<N>.png` plus `vram_fbp<fbp>_tick<N>.png/.rgba` for every
  framebuffer base in play. Each line prints
  `topbottom_match=%.1f%%`, so a doubled picture can be attributed to VRAM
  (already duplicated in the buffer) or to present/deinterlace (only duplicated
  in the PNG).

### 64-px vertical seams (fixed)
- Cause: the display copy is drawn as 64-px-wide sprites whose right edge is a
  half-open float (`x1 = 63.5, 127.5, ...`). `DrawSprite` truncated `x1` to int
  and subtracted one more, so the last column of every tile was never written:
  black single columns at `x=63,127,...,639`.
- Fix in `gs_cpu_backend.cpp` `DrawSprite`: compute float `fx0/fy0/fx1/fy1`,
  then `x0=ceil(fx0)`, `y0=ceil(fy0)`, `x1=ceil(fx1)-1`, `y1=ceil(fy1)-1`,
  `spanX=x1-x0+1` (and `spanY`). A degenerate sprite (both vertices equal or
  falling inside one pixel) still renders one pixel, which the GS tests require.
- Verification: `ps2x_tests` `526/526`; `ps2_runtime` and `ps2x_tests` rebuilt
  with `tools\llvm-mingw`, then `enthusia_entry` relinked.
- `PS2X_VRAM_DUMP=logs\vramdump_fix` run: `logs/check_seams.py` reports
  `blackcols=0 seamcols=[]` for every drawn tick (ticks 2-73 are pre-draw black
  frames), and columns 62-65 / 126-129 are identical (`115`, then `171`, `215`,
  `255` as the intro fades).
- `topbottom_match` rose from ~0% to ~66% and rows 0-447 are all populated, but
  the dump landed on the intro white fade, so the doubled image cannot be
  judged from these frames.

### Doubled image (fixed: interlaced frame-mode present)
- Cause: `GsSetCrt` sets `SMODE2=0x3` (interlaced, frame mode) and the game
  renders a 224-line field, but `PresentFromLocalMemory` ignored `SMODE2` and
  read all 448 lines of the buffer. The second half came out as a repeated
  picture (three dark bands at rows 92-128, 224-255 and 442-447 on the KONAMI
  screen).
- Fix in `gs_cpu_backend.cpp`: `presentationReadHeight` returns
  `(display_height+1)/2` when `INT=1 && FFMD=1`; `expandFieldRowsToDisplay`
  repeats each read row to the full display height (nearest mapping, bottom-up).
  Field mode (`FFMD=0`) and progressive modes still present the whole buffer.
- `CopyFrameToHostRgba` keeps its source-row contract; only the present path and
  the preferred/context fallbacks now pass the read height and expand.
- New CTest "interlaced frame mode reconstructs the frame from one field";
  `ps2x_tests` `527/527`.
- Log proof:
  `[present:mode] smode2=0x3 interlaced=1 ffmd=1 display=640x448 read=640x224 output=640x448`.
  `logs/fieldcheck.py` on `logs/vramdump_field2` reports present == buffer field
  row `y/2` at `100%` for ticks 32-122 (`direct=8%`) and ticks 212-242
  (`direct=75-77%`). The KONAMI logo is one centred band `184-257` instead of
  three separate bands.
- `PS2X_VRAM_DUMP` now dumps every 30 ticks up to 16 frames (was every 6, 12
  frames) so boot logos and menus are covered.

### Heap / track-hang check
- Every run prints
  `[SetupHeap] base=0x4f281c alignedBase=0x4f2820 size=0xffffffff runtimeBase=0x4f2820 runtimeEnd=0x4f2820`.
  `size=0xFFFFFFFF` is the "rest of RAM" sentinel; `SetupHeap` maps it to
  `0x01F00000`, so the guest heap really is `0x4f2820..0x01F00000` (~26.6 MB).
  `runtimeEnd == base` is the allocation cursor before any allocation, not a
  zero-size heap; `EndOfHeap` returns `0x01F00000`.
- Found a real size wraparound in the IOP allocator:
  `IopMemory::allocate` aligned with `(value + 15) & ~15`, so a `0xFFFFFFFF`
  request became a successful zero-length allocation. It now rejects sizes
  above `0xFFFFFFF0` and returns 0 instead.
- Rebuilt `ps2_iop` and relinked `enthusia_entry`; no build or link errors.



### Track-load hang (fixed: FPU compares used host NaN semantics)
- The load spin at `0x19f740` is a float-keyed record scan. The key `0x47EF78`
  is a static `0xFFFFFFFF` (five such words at `0x47EF78..0x47EF8B`); it is only
  read by five `lui $x,0x48` + `lwc1 -0x1088/-0x1084/...($x)` sites and never
  written (`logs/scan_47ef.py` finds no store with a computed EA in the range).
- The scanned array at `0x37e1a8` is terminated by the record at `0x37e1c0`,
  whose first word is also `0xFFFFFFFF`. The ELF data, the sentinel and the
  terminator all agree: exponent 255 is an ordinary exponent on the EE FPU, so
  `0xFFFFFFFF` is a finite value and `c.eq.s` on the two identical words is
  true.
- A host float cannot represent that: `0xFFFFFFFF` is a NaN, and
  `((float)a == (float)b)` is false for NaN. The loop therefore walked past the
  terminator into unrelated RDRAM (`scanPtr` reached `0x7813f0`, index 350598).
- Fix in `ps2_runtime_macros.h`: add `ps2_fcmp_eq/lt/le` (plain host compare for
  normal operands, `ps2_to_double` for exponent-255 or exponent-0-with-mantissa)
  and route all 16 `FPU_C_*_S` predicates through them. The unordered predicates
  are constant false and each ordered/unordered pair collapses, matching the
  existing "exponent 255 is ordinary" arithmetic model.
- New regression test `FPU compares use the PS2 value model, not host NaN` in
  `ps2_float_semantics_tests.cpp`; `ps2x_tests` is `528/528`.
- `ps2_runtime_macros.h` is included by every generated guest file, so this is a
  full recompile of `output/recompiled` (10,292 files), not a fast relink.



### Car/track-load stall — deep debug session (in progress, NOT fixed)

Root-cause hunt for the hang at car/track load. Confirmed via thread dumps that
EE thread 2 (`entry=0x2ba690`) parks forever in `WaitSema(3)`; the job producer
stops posting after a ~1.3 MB EE→IOP `sceSifSetDma` burst. VU1/VIF1/GIF verified
healthy (microcode lands, ~75k clean MSCAL runs, XGKICKs succeed, VIF1 keeps
processing). The stall is a **file-load op for `099_00/mesh.vgs`** stuck in the
game's C++ async loader state machine (singleton `0x4CB860`): main state parks
at 0 with op ptr `+0x483C = 0x48C9A8` (a `.rodata` filename) never cleared, while
the byte-progress sub-machine `+0x4810` reached state 5 (completed). No
`sceCdRead`/`sceCdSearchFile` was ever issued for it. IOP side: SDDRVIOP channel
flag halfwords (`0x6B214`/`0x6B250`, bit15=ready) stay 0 — its "start channel"
RPC sub-command (id=2 → `func_002C50`) never arrives, consistent with the EE
loader being stalled upstream. Leading hypothesis (user's): a cache/compare
returns "hit" on x86 where PS2 returned "miss" (FPU-sentinel class bug), so the
loader believes the file is already loaded, no I/O is issued, and the completion
callback never fires.

#### Code changes made this session
- `ps2xIOP/.../iop_memory.h/.cpp`: added public `raiseInterrupt(irq, delayCycles)`
  (wraps private `queueInterrupt`); added IOP read-watch + write-watch plumbing
  (`setReadWatch`/`setWriteWatch`, env `PS2X_IOP_RDWATCH`/`PS2X_IOP_WRWATCH`,
  `[iop:rdwatch]`/`[iop:wrwatch]` logs tagged with guest thread id,
  `setCurrentThreadId` member).
- `ps2xIOP/.../iop_emulator.cpp/.h`: `runCpu` call sites set
  `memory.setCurrentThreadId(next->id)`; `onSifTransfer` (~line 978) now calls
  `rpc.onSifTransfer` then, on `SifTransferPhase::AfterCopy`, raises IOP IRQ
  **42 (SIF0, EE→IOP)** / **43 (SIF1, IOP→EE)** for `SetDma`/`GetOtherData`
  kinds with 128-cycle delay. (IRQ numbers corrected from initial wrong 18/19 to
  the real IOP map: SIF0=0x2A=42, SIF1=0x2B=43 per ps2sdk enum.)
- `ps2xIOP/.../iop_intrman.cpp`: `[iop:irq]` trace for RegisterIntrHandler /
  EnableIntr / DisableIntr / dispatchInterrupt.
- `ps2xIOP/.../iop_kernel.cpp/.h`: `[iop:sema]` trace for Create/Wait/Signal/
  WaitNowait/Wait-block.
- `ps2xIOP/.../services/iop_rpc.cpp`: `[iop:rpc]` dispatch trace (sid/rpc/fn/
  buf/send) + `[iop:sifsetdma]` for IOP→EE `sceSifSetDma` + handleRpc tracing.
- `ps2xRuntime/.../Kernel/Syscalls/RPC.cpp`: `[rpc:call]` trace in sceSifRpcCall.
- `ps2xRuntime/.../Kernel/EeScheduler.cpp` + `ps2_runtime.cpp`: `[sema]` trace
  (env `PS2X_SEMA_TRACE`), EE IRQ add/dispatch/cause trace (env `PS2X_IRQ_TRACE`),
  `[pcwatch]` guest-PC entry watch (env `PS2X_PC_WATCH`), per-120-tick dumps of
  EE+IOP thread tables and `iopInsn` pulse, fp-slot RAM scan/watch
  (`findRdramDword`/`watchRdramWrite`, `[fpwatch]`), and **`PS2X_MEMDUMP`** env:
  periodic hex dumps of arbitrary `ee:`/`iop:` ranges every tick sample.
- `ps2xRuntime/.../ps2_memory.cpp/.h` + `ps2_memory.h`: `findRdramDword`,
  `watchRdramWrite`, `noteRdramWriteWatch` (logs covering writes).
- `ps2xRuntime/.../ps2_vif1_interpreter.cpp`, `ps2_vu1_core.cpp/.h`: VU1 call
  trace (`[vu1call]`: pc/stoppedByD/stoppedByT/ended/codeHiWater/codeNz),
  XGKICK 64-byte pre-kick dump with nonzero count, MPG hiWater logging,
  VIF1 per-1024-command counter (`[vif1stat]`).
- Built a standalone rabbitizer-based MIPS disassembler at
  `logs/disasm/disasm.exe` (+ `disasm.c`, `sddrv_iop_text.bin`, `ee_text.bin`,
  `ee_rodata.bin`, `sddrv_full.txt`) — objdump in this env lacks MIPS support.

#### Key addresses discovered (for next session)
- Loader singleton: `func_2BA8C8` returns `0x4CB860`. State `+0x480C`→`0x4D006C`,
  op/filename ptr `+0x483C`→`0x4D009C`, sub-op `+0x4840`→`0x4D00A0`,
  byte-progress sub-machine `+0x4810`→`0x4D0070` (state `+0x0`, done flag `+0x24`).
- State dispatch: `sub_002BB698` jump table `0x492AA0` (states 0-4 →
  `func_2BBB50`/`func_2BBD28`/`func_2BBE28`/`func_2BBEC8`/`func_2BBF20`).
- SDDRVIOP.IRX loads at IOP base `0x64400`; RPC server fn = module base (vaddr 0);
  24 RPC handlers table at vaddr `0x4CF0`; sub-command jump table `0x4BC8`
  (id=2 → channel-start `func_002C50` sets flag bit15).
- IOP channel structs: `0x6B1E0`/`0x6B21C` (stride 0x3C), flags `+0x34` →
  `0x6B214`/`0x6B250`; stream buffers vaddr `0x5DE0`+ch*0x800.
- Course file strings in `.rodata`: `"%03d_00/mesh.vgs"`, `"%03d_00.pos"`,
  `"%03d_00.scp"`, `"%08d.vdp"`, `"%08d.ccd"`, `"099_00/mesh.vgs"` @ `0x48C9A8`.
- `sceCdSearchFile` found `\ENTHUSIA\D000.BIN;1` (lsn 0x100000) and
  `\ENTHUSIA\D001.BIN;1` (lsn 0x100009, ~900 MB archive).

#### Pending instrumentation (next step, not yet built)
- Write-watch on `0x4D009C`/`0x4D006C`/`0x4D0070` (op ptr/state/sub-state) with
  old+new values to settle Reading A vs B.
- LBN→path map so `sceCdRead` logs resolved filenames.
- Dump file-cache entry for `099_00/mesh.vgs` (search RAM for ptr `0x48C9A8`).
- Parse ISO9660 → D001.BIN extent, read archive header, find mesh.vgs entry LSN;
  compare extracted `game/ENTHUSIA/D001.BIN` vs raw ISO
  `game/Enthusia - Professional Racing (USA).iso`.

---

## Phase 2 — Native renderer pivot (2026-12-08)

Software GS emulation abandoned. Goal: capture raw GIF/VU1 geometry and feed an
external OpenGL renderer (model: `test/study-gt4/native/gs_stream`,
`test/Study-Crash-Windows-port`). Three ordered changes implemented:

### 1. CDVD deadlock bypass (`src/lib/Kernel/Stubs/CD.cpp`)
- `WSCdvdMgr_c::field8` = "read in progress" flag at EE phys `0x4CA7D8`.
  `func_2BA0B0` (StartRead) sets it to 1, issues `sceCdRead`, and the loader
  state machine (`func_2BA2A0` via WSCdvdHandle vtable) only advances when it
  reads 0. Our `sceCdRead` is synchronous but nothing cleared the flag.
- Added `clearWscdvdMgrBusy()` — writes u32 0 at `0x4CA7D8` via
  `getMemPtr(rdram, ...)`. Called from `sceCdSync` and `sceCdSyncS`
  (the game's polling pair; `sceCdGetError` left alone).

### 2. Software GS disabled (`src/lib/gs/gs_null_backend.{h,cpp}` + gs_frontend.cpp)
- New `GSNullBackend : public GSRasterBackend` — all draw ops are no-ops;
  VRAM read/write return 0/dropped; `SnapshotVram` returns zeroed buffer;
  `Present` returns empty `PresentationFrame`.
- `gs_frontend.cpp`: `makeGsBackend()` picks backend by env
  `PS2X_GS_BACKEND` — `cpu` restores `GSCpuBackend`, **default is now null**.
  GIF tag parsing, arbiter, counters all still run in `GSFrontend`.
- `ps2xRuntime/CMakeLists.txt`: added `src/lib/gs/gs_null_backend.cpp`.

### 3. Native geometry capture
- `src/lib/ps2_memory.cpp` `submitGifPacket()`: env `PS2X_GIF_DUMP=<dir>`
  appends every GIF packet (all paths: Path1 XGKICK, Path2 VIF1, Path3 DMA
  chain) to `<dir>/gif_stream.bin` as records `[u32 pathId][u32 size][payload]`.
  This is the complete raw GS input stream — the artifact the OpenGL backend
  will consume (equivalent of gt4's gs_stream producer side).
- `src/lib/vu/ps2_vu1_core.cpp` `startXgkick()`: env `PS2X_VU1_DUMP=<dir>`
  writes the full VU1 data-memory snapshot (`m_activeVuData`,
  `m_activeVuDataSize` = 16 KB) per kick to `<dir>/vu1_NNNNNN.bin`, for
  offline vertex-stride analysis (XYZ/UV/color layout).

### Build notes
- `ninja` must be on PATH (e.g. Espressif toolchain dir); `ccache` at
  `tools/bin/ccache.exe` — prepend both to PATH.
- CMake re-configure now passes `-DFETCHCONTENT_FULLY_DISCONNECTED=ON`
  (cached) — otherwise regen fails offline trying to git-update
  imgui_colortextedit / re-download ffmpeg.
- ps2_runtime + enthusia_entry both build clean with the changes.

### Run recipe (next session)
```powershell
$env:PS2X_GIF_DUMP = "logs\gif"
$env:PS2X_VU1_DUMP = "logs\vu1"
New-Item -ItemType Directory -Force $env:PS2X_GIF_DUMP, $env:PS2X_VU1_DUMP
build\enthusia_entry.exe
```

### Native capture results (run 2026-12-08 ~16:30-17:15)
- field8 bypass v1 (sceCdSync/S clear) did NOT unblock the course-99 stall;
  v2 added: force-clear `0x4CA7D8` every runtime tick (`PS2X_CDBUSY_CLEAR`,
  default on) + clear inside `sceCdRead`/`sceCdReadIOPm`. Stall persists —
  field8 was not the real gate.
- Dumps produced anyway: `logs/vu1/vu1_*.bin` (840k×16KB VU1 mem snapshots),
  `logs/gif/gif_stream.bin` (~3GB, `[u32 path][u32 size][payload]` records).
- Extractors in `tools/analysis/`: `scan_gif.c`, `extract_path.c` (param path),
  `p1render.py`/`p2render.py`/`p2tris.py`/`p2obj.py`.
- **KEY FINDING: geometry is on Path2 (VIF1→GIF), not Path1 (XGKICK).**
  Path1 = 422k records but ~99.9% of XYZ2 payloads are the constant degenerate
  `[1,0xfffffffc,0]` — XGKICK carries sync/marker traffic, not meshes.
  Path2 = 622k records / 1.6GB with real varied XYZ2, UV, RGBAQ, REGLIST and
  IMAGE (texture) tags.
- Vertex decode (verified vs `gs_frontend.cpp writeRegisterPacked` +
  Crash `ee/gif.cpp`): PACKED tag regs=[ST(2),RGBAQ(1),XYZ2(5)] etc; quadword =
  lo(q0|q1<<32),hi(q2|q3<<32); XYZ2: x=lo&0xFFFF/16, y=(lo>>32)&0xFFFF/16,
  z=hi&0xFFFFFFFF/65536; RGBAQ: r=lo&FF,g=(lo>>32)&FF,b=hi&FF,a=(hi>>32)&FF;
  UV: u=lo&0x3FFF/64, v=(lo>>32)&0x3FFF/64; prim type 4=tri-strip.
- Verified visually: ASCII raster of p2 records ~590000 shows diagonal
  track-surface triangles; `logs/gif/track_frame.obj` = 2089 verts/926 tris.
- Path2 records are per-VIF1-packet, not frame-aligned; frame boundaries need
  vsync correlation (future work).

## Phase 3 — Extracted-volume VFS + field8 bypass removal (current)

- EnthusiaVolumeFS patched (`VolumeManager.cs`): `UnpackAll` now writes
  `manifest.csv` (index,"path",sectorOffset,sectorCount) before extracting.
  Re-ran on D000.BIN/SLUS_20967 → 4077 entries in
  `game/ENTHUSIA/output/manifest.csv` (e.g. idx109 `map/vgs/099_00/mesh.vgs`
  @sector 543448×10; idx153 `pack/mappk/099_00.map` @641450×1413).
- CD layer findings (`logs/run_clean.log`): game searches
  `\ENTHUSIA\D000.BIN;1`→pseudo-LBN 0x100000 (TOC, 4080 entries) and
  `\ENTHUSIA\D001.BIN;1`→pseudo-LBN 0x100009 (1.9GB). Archive member reads =
  pseudoLBN + sectorOffset → resolved to loose `game/ENTHUSIA/D001.BIN`.
  No cdImage configured; all reads go through registered pseudo-LBN files.
- `Support.h`: added `g_cdMemberMap` + `ensureCdMemberMap()` (loads
  `<cdRoot>/ENTHUSIA/output/manifest.csv` or `<cdRoot>/output/manifest.csv`)
  and `readCdMemberRange()` — in `readCdSectors`, when the resolved file is
  `d001.bin` and the requested byte range lies entirely inside one manifest
  member, reads are served from the extracted file instead of D001.BIN.
  Reads spanning member boundaries fall back to the whole archive file.
- field8 bypass REMOVED per request: deleted `clearWscdvdMgrBusy()` and all
  4 call sites in CD.cpp (sceCdRead, sceCdSync, sceCdSyncS, sceCdReadIOPm)
  and the default-ON `PS2X_CDBUSY_CLEAR` per-tick memset block in
  ps2_runtime.cpp. Loader now runs "real" — testing whether it advances
  with extracted files served.
- All dump paths verified env-gated (off unless env var set): GIF_DUMP,
  VU1_DUMP, FRAME_DUMP, VRAM_DUMP, MEMDUMP, MPEG_DUMP, VIF1_DUMP,
  AUDIO_CAPTURE, plus trace/watch vars. No default-on file writes remain.

## Phase 4 — VU1 XGKICK ring-buffer fix (current)

- **Bug**: `progressXgkick()` in `tools/PS2Recomp/ps2xRuntime/src/lib/vu/ps2_vu1_core.cpp`
  aborted any kick once `sourceBytes >= activeVuDataSize + 16` (one 16 KB lap
  of VU1 data memory). Wrong: XGKICK addresses are 10-bit and wrap 0x3FFF→0,
  and a single kick legitimately streams far more than 16 KB (VU1 data RAM is
  used as a ring buffer for large packets). Every VU1-generated packet was
  being dropped before reaching the GIF.
- **Fix**: removed the one-lap abort. Reads wrap via
  `(sourceAddress + sourceBytes + i) % m_activeVuDataSize`; the only cap is
  `kMaxBufferSize` (8 MB) via `ensurePacketCapacity` plus a
  `sourceBytes >= kMaxBufferSize` fail guard.
- **Verified against capture**: `logs/oldLogs/vif1dump*/kick.bin` shows a
  valid GIFtag chain starting at kick source 0x2000 with an EOP tag at
  ~66 KB copied — far past the old 16 KB abort point.
- **Result**: GS stats (`PS2X_GS_STATS=1`, `PS2X_GS_BACKEND=cpu`) now show
  ~6000 tristrip prims/s sustained, ~32k textured prims/s, ~76 Mpx/s
  written — the EE→VIF1→VU1→XGKICK→GIF→GS path is live end-to-end. Prior
  to the fix, only immediate-mode GIF UI (type-6 sprites) rendered.
- **Remaining bug (open)**: in the car-preview scene the screen shows flat
  untextured rectangles/blocks that get progressively blockier/darker over
  time. Car geometry is submitted (tristrip count grows to ~1.4M over a run)
  but the car is not visibly drawn. Hypotheses, unconfirmed:
  1. Rare XGKICK failures remain (`tag exceeds cap`, `no EOP within
     transfer cap` — kicked bytes looked like vertex float data, not
     GIFtags; may be microprogram output-address or MSCAL-state issue).
  2. Car geometry may take the Path2 (VIF1→GIF direct) route with broken
     UNPACK/vuAddr targeting.
  3. Progressive blackening suggests GS register/VRAM state drift
     (TEST/FRAME regs, CLUT/texture overwrites) — needs per-frame VRAM
     diffing across the corruption window.
- **Debug recipe**: `$env:PS2X_GS_BACKEND="cpu"; $env:PS2X_GS_STATS="1";
  $env:PS2X_FRAME_DUMP="logs\framedumpX"; $env:PS2X_VRAM_DUMP="logs\vramdumpX"`
  then run to the car-preview screen and quit. NOTE: env vars must be set
  with PowerShell `$env:` syntax — `set VAR=1` is cmd-only and silently does
  nothing in PowerShell.
- **Instrumentation added this phase**: `PS2X_FRAME_DUMP` now creates its
  output dir (was silently failing); VRAM dump cap raised 16→64; cumulative
  `[gs:primhist]` histogram every 16384 draws; `[gsstats]` per-5s reporter.
