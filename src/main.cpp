/**
 * Enthusia Professional Racing - Static Recompilation
 * Host entry point for the recompiled game.
 *
 * Usage:
 *   enthusia_entry [options] [path/to/SLUS_209.67]
 *
 * Options use the usual conventions: long options start with "--", short
 * options start with "-". Run with --help for the full list.
 */

#include <cstdio>
#include <cstring>
#include <filesystem>
#include <string>

#include "ps2_runtime.h"
#include "game_overrides.h"

namespace fs = std::filesystem;

namespace {
    constexpr const char* kDefaultElfName = "SLUS_209.67";

    fs::path findDefaultElf() {
        static const char* kCandidates[] = {
            "SLUS_209.67",
            "game/SLUS_209.67",
            "../game/SLUS_209.67",
            "../../game/SLUS_209.67",
        };

        for (const char* candidate : kCandidates) {
            std::error_code ec;
            if (fs::exists(candidate, ec)) {
                return fs::path(candidate);
            }
        }

        return fs::path(kDefaultElfName);
    }

    void printUsage(const char* program) {
        std::printf(
            "Usage: %s [options] [path/to/SLUS_209.67]\n"
            "\n"
            "Options:\n"
            "  -h, --help              Show this help and exit\n"
            "  -v, --version           Show version information and exit\n"
            "  -e, --elf <path>        Load the game ELF from <path>\n"
            "  -g, --game-dir <dir>    Look for %s in <dir>\n"
            "  --                      Treat the remaining arguments as paths\n"
            "\n"
            "With no path, the launcher looks in game/ (and its parent\n"
            "directories) relative to the current working directory.\n",
            program, kDefaultElfName);
    }

    bool looksLikeOption(const std::string& arg) {
        return arg.size() > 1 && arg[0] == '-';
    }
}

int main(int argc, char** argv) {
    std::setvbuf(stdout, nullptr, _IONBF, 0);

    fs::path elfPath;
    fs::path gameDir;
    bool haveElf = false;
    bool endOfOptions = false;

    for (int i = 1; i < argc; ++i) {
        const std::string arg = argv[i];

        if (!endOfOptions && arg == "--") {
            endOfOptions = true;
            continue;
        }

        if (!endOfOptions && (arg == "-h" || arg == "--help")) {
            printUsage(argv[0]);
            return 0;
        }

        if (!endOfOptions && (arg == "-v" || arg == "--version")) {
            std::printf("%s\n%s\n", getEnthusiaVersionString(), getEnthusiaBuildInfo());
            return 0;
        }

        auto requireValue = [&](const char* option) -> const char* {
            if (i + 1 >= argc) {
                std::fprintf(stderr, "ERROR: option %s requires a value\n", option);
                return nullptr;
            }
            return argv[++i];
        };

        if (!endOfOptions && (arg == "-e" || arg == "--elf")) {
            const char* value = requireValue(arg.c_str());
            if (value == nullptr) {
                return 2;
            }
            elfPath = fs::path(value);
            haveElf = true;
            continue;
        }

        if (!endOfOptions && (arg == "-g" || arg == "--game-dir")) {
            const char* value = requireValue(arg.c_str());
            if (value == nullptr) {
                return 2;
            }
            gameDir = fs::path(value);
            continue;
        }

        if (!endOfOptions && looksLikeOption(arg)) {
            std::fprintf(stderr, "ERROR: unknown option: %s\n", arg.c_str());
            std::fprintf(stderr, "       Run %s --help for usage.\n", argv[0]);
            return 2;
        }

        if (haveElf) {
            std::fprintf(stderr, "ERROR: more than one ELF path was given (%s)\n", arg.c_str());
            return 2;
        }
        elfPath = fs::path(arg);
        haveElf = true;
    }

    if (!haveElf) {
        if (!gameDir.empty()) {
            elfPath = gameDir / kDefaultElfName;
        } else {
            elfPath = findDefaultElf();
        }
    }

    std::printf("Enthusia Professional Racing - Static Recompilation\n");
    std::printf("==================================================\n\n");

    std::error_code ec;
    if (!fs::exists(elfPath, ec)) {
        std::fprintf(stderr, "ERROR: ELF not found: %s\n", elfPath.string().c_str());
        std::fprintf(stderr,
                     "       Place the game ELF in game/ or pass its path with --elf <path>.\n");
        return 1;
    }

    std::printf("Loading ELF: %s\n", elfPath.string().c_str());

    PS2Runtime runtime;
    if (!runtime.initialize("Enthusia Professional Racing")) {
        std::fprintf(stderr, "ERROR: Failed to initialize PS2 runtime\n");
        return 1;
    }

    registerEnthusiaOverrides(runtime);
    applyEnthusiaPatches(runtime);
    registerEnthusiaStubs(runtime);

    if (!runtime.loadELF(elfPath.string())) {
        std::fprintf(stderr, "ERROR: Failed to load ELF: %s\n", elfPath.string().c_str());
        return 1;
    }

    std::printf("Starting Enthusia Professional Racing...\n");
    runtime.run();

    std::printf("...Game stopped\n");
    return 0;
}
