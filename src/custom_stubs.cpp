/**
 * Enthusia Professional Racing - Custom Stubs
 *
 * The PS2Recomp runtime already ships implementations for every entry in
 * ps2_call_list.h, so this translation unit is intentionally empty.
 *
 * To add Enthusia-specific behaviour, either:
 *   - bind an existing handler to a guest address from game_overrides.cpp via
 *     ps2_game_overrides::bindAddressHandler(), or
 *   - implement a stub with the runtime ABI
 *     void handler(uint8_t* rdram, R5900Context* ctx, PS2Runtime* runtime);
 *     in this file and bind it the same way.
 */

#include "ps2_runtime.h"
#include "ps2_stubs.h"
