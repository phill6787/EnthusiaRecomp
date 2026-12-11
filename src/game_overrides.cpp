/**
 * Enthusia Professional Racing - Game Overrides
 * Game-specific runtime overrides and patches.
 *
 * Everything here is opt-in: the runtime already provides working default
 * implementations for all PS2 stubs. Add Enthusia-specific bindings or
 * patches as the game gets reverse engineered.
 */

#include <cstdio>
#include <cstdlib>
#include <string_view>

#include "ps2_runtime.h"
#include "game_overrides.h"

// Defined in the runtime's game_overrides.cpp. The project header of the same
// name shadows the runtime header on the include path, so declare it here.
namespace ps2_game_overrides {
bool bindAddressHandler(PS2Runtime& runtime, uint32_t address, std::string_view handlerName);
}

namespace {

// lgDevInit (0x002E3C78) initialises the Logitech wheel driver over SIF RPC.
// The wheel driver used to spin forever waiting for client->server to become
// non-null because LGDEVW.IRX never registered its RPC server. The IOP now
// implements the thfpool imports the driver needs, so the real init path runs
// by default. Set ENTHUSIA_SKIP_WHEEL_INIT=1 to bypass it for debugging.
//
// The wheel is optional and the caller (sub_00189F20) ignores this function's
// return value, so when the bypass is enabled it reports success and returns.
void enthusiaSkipLgDevInit(uint8_t* /*rdram*/, R5900Context* ctx, PS2Runtime* /*runtime*/) {
    setReturnS32(ctx, 0);
    ctx->pc = getRegU32(ctx, 31); // return to $ra
}

} // namespace

void registerEnthusiaOverrides(PS2Runtime& runtime) {
    std::printf("Registering Enthusia-specific overrides...\n");

    // 0x002E5F98 is the libcdvd wrapper for sceCdSearchFile (it tail-calls
    // sceCdLayerSearchFile with layer = 0). The analyzer mapped the inner
    // stub at 0x002E5C98 but not this wrapper, so the generated function table
    // has a hole that the game jumps into during boot. Bind it to the runtime
    // implementation instead of regenerating the whole function map.
    if (!ps2_game_overrides::bindAddressHandler(runtime, 0x002E5F98u, "sceCdSearchFile")) {
        std::printf("Failed to bind sceCdSearchFile @ 0x002E5F98\n");
    }

    // Debug escape hatch: skip the optional force-feedback wheel driver init.
    if (std::getenv("ENTHUSIA_SKIP_WHEEL_INIT") != nullptr) {
        if (!runtime.replaceFunction(0x002E3C78u, enthusiaSkipLgDevInit)) {
            std::printf("Failed to bind lgDevInit skip @ 0x002E3C78\n");
        } else {
            std::printf("ENTHUSIA_SKIP_WHEEL_INIT=1: bypassing lgDevInit\n");
        }
    }

    std::printf("Enthusia overrides registered\n");
}

void applyEnthusiaPatches(PS2Runtime& runtime) {
    (void)runtime;
    std::printf("Applying Enthusia-specific patches...\n");

    // Apply memory/instruction patches here once they are identified.

    std::printf("Enthusia patches applied\n");
}

void registerEnthusiaStubs(PS2Runtime& runtime) {
    (void)runtime;
    std::printf("Registering Enthusia-specific stubs...\n");

    // Bind Enthusia-specific stub handlers here. Custom stub implementations
    // must use the runtime stub ABI:
    //   void handler(uint8_t* rdram, R5900Context* ctx, PS2Runtime* runtime);
    // then bind their guest address with ps2_game_overrides::bindAddressHandler.

    std::printf("Enthusia stubs registered\n");
}

const char* getEnthusiaVersionString() {
    return "Enthusia Professional Racing (USA) - Static Recompilation";
}

const char* getEnthusiaBuildInfo() {
    static char buildInfo[256];
    std::snprintf(buildInfo, sizeof(buildInfo),
                  "Build: %s %s, Compiler: %s",
                  __DATE__, __TIME__,
#if defined(__GNUC__)
                  "GCC"
#elif defined(_MSC_VER)
                  "MSVC"
#else
                  "Unknown"
#endif
    );
    return buildInfo;
}
