/**
 * Enthusia Professional Racing - Game Overrides Header
 * Declarations for game-specific runtime overrides
 */

#ifndef ENTHUSIA_GAME_OVERRIDES_H
#define ENTHUSIA_GAME_OVERRIDES_H

#include <cstdint>

// PS2Runtime lives in the global namespace (see ps2xRuntime/include/ps2_runtime.h).
class PS2Runtime;

/**
 * Register Enthusia-specific overrides with the runtime
 * This function should be called during runtime initialization
 */
void registerEnthusiaOverrides(PS2Runtime& runtime);

/**
 * Apply Enthusia-specific patches to the runtime
 */
void applyEnthusiaPatches(PS2Runtime& runtime);

/**
 * Register Enthusia-specific stub implementations
 */
void registerEnthusiaStubs(PS2Runtime& runtime);

/**
 * Get Enthusia version string
 */
const char* getEnthusiaVersionString();

/**
 * Get Enthusia build information
 */
const char* getEnthusiaBuildInfo();

// Enthusia-specific memory regions
namespace enthusia_memory {
    const uint32_t MAIN_RAM_START = 0x00000000;
    const uint32_t MAIN_RAM_SIZE = 0x02000000; // 32MB
    const uint32_t MAIN_RAM_END = MAIN_RAM_START + MAIN_RAM_SIZE;

    const uint32_t SCRATCH_PAD_START = 0x70000000;
    const uint32_t SCRATCH_PAD_SIZE = 0x00400000; // 4MB
    const uint32_t SCRATCH_PAD_END = SCRATCH_PAD_START + SCRATCH_PAD_SIZE;

    const uint32_t IOP_RAM_START = 0x1FC00000;
    const uint32_t IOP_RAM_SIZE = 0x00200000; // 2MB
    const uint32_t IOP_RAM_END = IOP_RAM_START + IOP_RAM_SIZE;

    const uint32_t HW_REGS_START = 0x10000000;
    const uint32_t HW_REGS_SIZE = 0x04000000; // 64MB
    const uint32_t HW_REGS_END = HW_REGS_START + HW_REGS_SIZE;

    // Game-specific regions (typical for Konami games)
    const uint32_t GAME_DATA_START = 0x00800000;
    const uint32_t GAME_DATA_SIZE = 0x00800000; // 8MB
    const uint32_t GAME_DATA_END = GAME_DATA_START + GAME_DATA_SIZE;

    const uint32_t GAME_CODE_START = 0x01000000;
    const uint32_t GAME_CODE_SIZE = 0x01000000; // 16MB
    const uint32_t GAME_CODE_END = GAME_CODE_START + GAME_CODE_SIZE;
}

// Enthusia-specific addresses (USA version SLUS_209.67)
// These will be populated as the game is reverse engineered
namespace enthusia_addresses {
    // Known function addresses (example - replace with actual addresses)
    // const uint32_t MAIN_ENTRY = 0x00100000;
    // const uint32_t GAME_LOOP = 0x00200000;

    // Memory-mapped I/O
    const uint32_t CDVD_REGISTER_BASE = 0x1F402000;
    const uint32_t SIF_REGISTER_BASE = 0x1F400000;
    const uint32_t INTC_REGISTER_BASE = 0x1F801000;
    const uint32_t TIMER_REGISTER_BASE = 0x1F801100;
    const uint32_t DMAC_REGISTER_BASE = 0x1F801080;
}

// Enthusia-specific constants
namespace enthusia_constants {
    const uint32_t CD_SECTOR_SIZE = 2048;
    const uint32_t CD_MAX_SECTORS = 2352;
    const uint32_t GAME_FRAME_RATE = 60;
    const uint32_t MAX_CARS = 300; // Enthusia has ~300 cars
    const uint32_t MAX_TRACKS = 15; // Number of tracks in the game

    // Game states
    enum class GameState : uint32_t {
        BOOT = 0,
        INITIALIZATION = 1,
        MENU = 2,
        RACE = 3,
        REPLAY = 4,
        GARAGE = 5,
        OPTIONS = 6,
        EXIT = 7
    };
}

#endif // ENTHUSIA_GAME_OVERRIDES_H
