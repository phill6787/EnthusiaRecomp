cmake_minimum_required(VERSION 3.20)

project(EnthusiaRecomp VERSION 0.1.0 LANGUAGES CXX)

# Set C++ standard
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Project description
set(PROJECT_DESCRIPTION "Static Recompilation of Enthusia Professional Racing using PS2Recomp")

# The recompiler emits SSE4.1 intrinsics (blendv, min/max_epi32,
# extract_epi64, shuffle_epi8) through ps2_runtime_macros.h, so host code
# must be compiled with SSE4.1 enabled.
if(CMAKE_CXX_COMPILER_ID MATCHES "Clang|GNU" AND
   NOT CMAKE_SYSTEM_PROCESSOR MATCHES "arm|ARM|aarch64|AARCH64")
    add_compile_options(-msse4.1)
endif()

# Configuration
option(ENTHUSIA_ENABLE_DEBUG "Enable debug features" ON)
option(ENTHUSIA_ENABLE_RUNTIME_LOGS "Enable runtime logging" ON)
option(ENTHUSIA_ENABLE_AGGRESSIVE_LOGS "Enable aggressive/verbose logging" OFF)
option(ENTHUSIA_ENABLE_DEBUG_UI "Enable debug UI" OFF)

# Paths
set(PS2RECOMP_DIR "G:/test/EnthusiaRecomp/tools/PS2Recomp" CACHE PATH "Path to PS2Recomp framework")
set(PS2RECOMP_BUILD_DIR "${PS2RECOMP_DIR}/out/build" CACHE PATH "PS2Recomp build directory")

# Recompiled sources produced by ps2_recomp
set(RECOMPILED_SRC_DIR "${CMAKE_CURRENT_SOURCE_DIR}/output/recompiled")

# Include directories
include_directories(
    ${CMAKE_CURRENT_SOURCE_DIR}/include
    ${PS2RECOMP_DIR}/ps2xRuntime/include
    ${PS2RECOMP_DIR}/ps2xRuntime/src/lib/Kernel
    ${PS2RECOMP_DIR}/ps2xRecomp/include
    ${PS2RECOMP_DIR}/ps2xAnalyzer/include
    ${PS2RECOMP_DIR}/ps2xIOP/include
    ${RECOMPILED_SRC_DIR}
)

# Source files
set(ENTHUSIA_SRC_FILES
    src/game_overrides.cpp
    src/custom_stubs.cpp
)

# Check if recompiled code exists
if(EXISTS "${RECOMPILED_SRC_DIR}")
    # Find all generated C++ files
    file(GLOB RECOMPILED_SRC_FILES "${RECOMPILED_SRC_DIR}/*.cpp")

    if(RECOMPILED_SRC_FILES)
        list(APPEND ENTHUSIA_SRC_FILES ${RECOMPILED_SRC_FILES})
        list(LENGTH RECOMPILED_SRC_FILES RECOMPILED_FILE_COUNT)
        message(STATUS "Found ${RECOMPILED_FILE_COUNT} recompiled source files")
    endif()
else()
    message(WARNING "Recompiled code not found at ${RECOMPILED_SRC_DIR}. Please run ps2_recomp first.")
endif()

# Create the recompiled library
add_library(enthusia_recompiled STATIC ${ENTHUSIA_SRC_FILES})

# Target compile definitions
target_compile_definitions(enthusia_recompiled
    PRIVATE
        ENTHUSIA_RECOMPILED=1
)

# Conditional compile definitions
if(ENTHUSIA_ENABLE_DEBUG)
    target_compile_definitions(enthusia_recompiled PRIVATE ENTHUSIA_DEBUG=1)
endif()

if(ENTHUSIA_ENABLE_RUNTIME_LOGS)
    target_compile_definitions(enthusia_recompiled PRIVATE PS2_RUNTIME_LOGS=1)
endif()

if(ENTHUSIA_ENABLE_AGGRESSIVE_LOGS)
    target_compile_definitions(enthusia_recompiled PRIVATE AGRESSIVE_LOGS=1)
endif()

# Include directories for recompiled code
target_include_directories(enthusia_recompiled
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/include
        ${PS2RECOMP_DIR}/ps2xRuntime/include
        ${PS2RECOMP_DIR}/ps2xRecomp/include
        ${PS2RECOMP_DIR}/ps2xIOP/include
        ${RECOMPILED_SRC_DIR}
)

# Prebuilt PS2Recomp runtime libraries.
set(PS2_RUNTIME_LIB "${PS2RECOMP_BUILD_DIR}/ps2xRuntime/libps2_runtime.a")
set(PS2_IOP_LIB "${PS2RECOMP_BUILD_DIR}/ps2xIOP/libps2_iop.a")
set(PS2_RAYLIB_LIB "${PS2RECOMP_BUILD_DIR}/_deps/raylib-build/raylib/libraylib.a")

foreach(PS2X_REQUIRED_LIB IN ITEMS "${PS2_RUNTIME_LIB}" "${PS2_IOP_LIB}" "${PS2_RAYLIB_LIB}")
    if(NOT EXISTS "${PS2X_REQUIRED_LIB}")
        message(FATAL_ERROR
            "Missing PS2Recomp runtime library: ${PS2X_REQUIRED_LIB}\n"
            "Build it first, e.g.:\n"
            "  cmake --build \"${PS2RECOMP_BUILD_DIR}\" --target ps2_runtime ps2_iop")
    endif()
endforeach()

# FFmpeg is compiled into ps2_runtime (PS2X_ENABLE_FFMPEG=ON) as DLL import libraries.
# ps2_runtime is linked here as a plain file path, so its INTERFACE link libraries do
# not propagate; name the import libs and stage the DLLs explicitly.
set(PS2X_FFMPEG_BIN_DIR "${PS2RECOMP_BUILD_DIR}/ThirdParty/ffmpeg-prefix/src/ffmpeg_external/bin")
set(PS2X_FFMPEG_IMPORT_LIBS
    "${PS2X_FFMPEG_BIN_DIR}/avcodec.lib"
    "${PS2X_FFMPEG_BIN_DIR}/avformat.lib"
    "${PS2X_FFMPEG_BIN_DIR}/avutil.lib"
    "${PS2X_FFMPEG_BIN_DIR}/swresample.lib"
    "${PS2X_FFMPEG_BIN_DIR}/swscale.lib"
)
foreach(PS2X_FFMPEG_LIB IN LISTS PS2X_FFMPEG_IMPORT_LIBS)
    if(NOT EXISTS "${PS2X_FFMPEG_LIB}")
        message(FATAL_ERROR
            "Missing FFmpeg import library: ${PS2X_FFMPEG_LIB}\n"
            "Reconfigure PS2Recomp with -DPS2X_ENABLE_FFMPEG=ON and build ps2_runtime.")
    endif()
endforeach()

file(GLOB PS2X_FFMPEG_RUNTIME_DLLS
    "${PS2X_FFMPEG_BIN_DIR}/avcodec*.dll"
    "${PS2X_FFMPEG_BIN_DIR}/avformat*.dll"
    "${PS2X_FFMPEG_BIN_DIR}/avutil*.dll"
    "${PS2X_FFMPEG_BIN_DIR}/swresample*.dll"
    "${PS2X_FFMPEG_BIN_DIR}/swscale*.dll"
    # Transitive dependencies of the codec DLL above.
    "${PS2X_FFMPEG_BIN_DIR}/zlib1.dll"
    "${PS2X_FFMPEG_BIN_DIR}/libwebp*.dll"
    "${PS2X_FFMPEG_BIN_DIR}/libsharpyuv.dll"
    "${PS2X_FFMPEG_BIN_DIR}/jxl*.dll"
    "${PS2X_FFMPEG_BIN_DIR}/brotli*.dll"
)

target_link_libraries(enthusia_recompiled
    PRIVATE
        ${PS2_RUNTIME_LIB}
        ${PS2_IOP_LIB}
        ${PS2_RAYLIB_LIB}
        ${PS2X_FFMPEG_IMPORT_LIBS}
        opengl32
        glu32
        winmm
        gdi32
        user32
        shell32
        ole32
        oleaut32
        uuid
        advapi32
        ws2_32
        bcrypt
        secur32
        pthread
)

# Create the main executable
add_executable(enthusia_entry
    src/main.cpp
)

# Link the recompiled library
target_link_libraries(enthusia_entry
    PRIVATE
        enthusia_recompiled
)

# Stage the FFmpeg runtime DLLs beside the executable.
add_custom_command(TARGET enthusia_entry POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
        ${PS2X_FFMPEG_RUNTIME_DLLS}
        "$<TARGET_FILE_DIR:enthusia_entry>"
    COMMENT "Staging FFmpeg runtime DLLs"
    VERBATIM)

# Static runtime (matches how the PS2Recomp tools are built with llvm-mingw)
target_link_options(enthusia_entry PRIVATE -static)

# Include directories for entry
target_include_directories(enthusia_entry
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/include
        ${PS2RECOMP_DIR}/ps2xRuntime/include
        ${PS2RECOMP_DIR}/ps2xIOP/include
)

# Install targets
install(TARGETS enthusia_entry DESTINATION bin)
install(TARGETS enthusia_recompiled DESTINATION lib)

# Custom targets for building recompiled code
add_custom_target(recompile_all
    COMMAND ${CMAKE_COMMAND} -E echo "Running PS2Recomp on Enthusia..."
    COMMAND ${PS2RECOMP_BUILD_DIR}/ps2xRecomp/ps2_recomp config/enthusia_config.toml
    WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}
    COMMENT "Recompile Enthusia ELF to C++"
    VERBATIM
)

add_custom_target(analyze_elf
    COMMAND ${CMAKE_COMMAND} -E echo "Analyzing Enthusia ELF..."
    COMMAND ${PS2RECOMP_BUILD_DIR}/ps2xAnalyzer/ps2_analyzer ./game/SLUS_209.67 config/enthusia_config.toml
    WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}
    COMMENT "Analyze Enthusia ELF"
    VERBATIM
)

# Output messages
message(STATUS "EnthusiaRecomp Configuration:")
message(STATUS "  PS2Recomp Directory: ${PS2RECOMP_DIR}")
message(STATUS "  Build Directory: ${PS2RECOMP_BUILD_DIR}")
message(STATUS "  Debug Enabled: ${ENTHUSIA_ENABLE_DEBUG}")
message(STATUS "  Runtime Logs: ${ENTHUSIA_ENABLE_RUNTIME_LOGS}")
message(STATUS "  Aggressive Logs: ${ENTHUSIA_ENABLE_AGGRESSIVE_LOGS}")

# Print configuration summary
message(STATUS "")
message(STATUS "==========================================")
message(STATUS "EnthusiaRecomp CMake Configuration Complete")
message(STATUS "==========================================")
message(STATUS "")
message(STATUS "To build:")
message(STATUS "  1. Place the game ELF in ./game/")
message(STATUS "  2. Run: cmake --build . --target recompile_all")
message(STATUS "  3. Run: cmake --build . --target enthusia_entry")
message(STATUS "")
