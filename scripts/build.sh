#!/bin/bash

# Enthusia Professional Racing - Build Script
# This script automates the build process for the static recompilation

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Print header
print_header() {
    echo -e "${BLUE}==================================================${NC}"
    echo -e "${BLUE}  Enthusia Professional Racing - Static Recompilation${NC}"
    echo -e "${BLUE}==================================================${NC}"
    echo ""
}

# Print section
print_section() {
    echo ""
    echo -e "${YELLOW}[$1]${NC} $2"
}

# Print success
print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

# Print error
print_error() {
    echo -e "${RED}✗${NC} $1"
}

# Print info
print_info() {
    echo -e "  ${BLUE}→${NC} $1"
}

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "${SCRIPT_DIR}")"
# PS2Recomp submodule checkout (override with: export PS2RECOMP_DIR=/path)
PS2RECOMP_DIR="${PS2RECOMP_DIR:-${PROJECT_DIR}/tools/PS2Recomp}"
PS2RECOMP_BUILD_DIR="${PS2RECOMP_DIR}/out/build"
PS2RECOMP_EXES="${PROJECT_DIR}/tools/ps2recompExes"

# Paths
ELF_FILE="${PROJECT_DIR}/game/SLUS_209.67"
CONFIG_FILE="${PROJECT_DIR}/config/enthusia_config.toml"
OUTPUT_DIR="${PROJECT_DIR}/output"
BUILD_DIR="${PROJECT_DIR}/build"

# Tools (built by scripts/build-Enthusia-tools.bat or equivalent)
ANALYZER_TOOL="${PS2RECOMP_EXES}/ps2_analyzer"
RECOMPILER_TOOL="${PS2RECOMP_EXES}/ps2_recomp"

# Check if tools exist
check_tools() {
    print_section "Checking Tools"
    
    if [ ! -f "${ANALYZER_TOOL}" ]; then
        print_error "PS2 Analyzer not found at ${ANALYZER_TOOL}"
        print_info "Please build PS2Recomp tools first (see docs/BUILD_WORKFLOW.md)"
        exit 1
    fi
    print_success "PS2 Analyzer found"
    
    if [ ! -f "${RECOMPILER_TOOL}" ]; then
        print_error "PS2 Recompiler not found at ${RECOMPILER_TOOL}"
        exit 1
    fi
    print_success "PS2 Recompiler found"
    
    if [ ! -f "${CONFIG_FILE}" ]; then
        print_error "Configuration file not found at ${CONFIG_FILE}"
        exit 1
    fi
    print_success "Configuration file found"
}

# Check if ELF exists
check_elf() {
    print_section "Checking ELF File"
    
    if [ ! -f "${ELF_FILE}" ]; then
        print_error "ELF file not found at ${ELF_FILE}"
        print_info "Place the Enthusia ELF in ${PROJECT_DIR}/game/ (e.g. SLUS_209.67)"
        print_info "The ELF can be extracted from the ISO using tools like:"
        print_info "  - ps2-extract"
        print_info "  - cdrdao"
        print_info "  - Or dumped from a PS2 console"
        exit 1
    fi
    print_success "ELF file found: ${ELF_FILE}"
    
    # Get ELF info
    if command -v readelf &> /dev/null; then
        print_info "ELF Information:"
        readelf -h "${ELF_FILE}" | head -20 | sed 's/^/  /'
    fi
}

# Run analyzer
run_analyzer() {
    print_section "Running Analyzer"
    
    print_info "Analyzing ELF file..."
    
    if [ ! -d "${OUTPUT_DIR}" ]; then
        mkdir -p "${OUTPUT_DIR}"
    fi
    
    # Run the analyzer
    "${ANALYZER_TOOL}" "${ELF_FILE}" "${CONFIG_FILE}" 2>&1 | while read -r line; do
        echo "  ${line}"
    done
    
    print_success "Analyzer completed"
}

# Run recompiler
run_recompiler() {
    print_section "Running Recompiler"
    
    print_info "Recompiling ELF to C++..."
    
    # Run the recompiler
    "${RECOMPILER_TOOL}" "${CONFIG_FILE}" 2>&1 | while read -r line; do
        echo "  ${line}"
    done
    
    # Check if recompiled code was generated
    RECOMPILED_DIR="${OUTPUT_DIR}/recompiled"
    if [ -d "${RECOMPILED_DIR}" ]; then
        COUNT=$(find "${RECOMPILED_DIR}" -name "*.cpp" | wc -l)
        print_success "Recompiler completed - Generated ${COUNT} C++ files"
    else
        print_error "Recompiler failed - No output generated"
        exit 1
    fi
}

# Build with CMake
build_cmake() {
    print_section "Building with CMake"
    
    print_info "Configuring CMake..."
    
    if [ ! -d "${BUILD_DIR}" ]; then
        mkdir -p "${BUILD_DIR}"
    fi
    
    # Run CMake (-S/-B; generator auto-detected: Ninja if present, else make)
    local GEN_ARGS=()
    if [ ! -f "${BUILD_DIR}/CMakeCache.txt" ]; then
        if command -v ninja &> /dev/null; then
            GEN_ARGS=(-G Ninja)
        fi
    fi
    cmake -S "${PROJECT_DIR}" -B "${BUILD_DIR}" "${GEN_ARGS[@]}" \
          -DCMAKE_BUILD_TYPE=Release 2>&1 | while read -r line; do
        echo "  ${line}"
    done
    
    print_info "Building project..."
    
    # Build the project
    cmake --build "${BUILD_DIR}" --parallel "$(nproc)" 2>&1 | while read -r line; do
        echo "  ${line}"
    done
    
    # Check if build succeeded (binary name varies by platform/generator)
    if ls "${BUILD_DIR}"/enthusia_entry* >/dev/null 2>&1; then
        print_success "Build completed successfully"
        print_info "Executable: ${BUILD_DIR}/enthusia_entry"
    else
        print_error "Build failed"
        exit 1
    fi
}

# Run the game
run_game() {
    print_section "Running Game"

    local EXE=""
    for candidate in "${BUILD_DIR}/enthusia_entry.exe" "${BUILD_DIR}/enthusia_entry"; do
        [ -f "${candidate}" ] && EXE="${candidate}" && break
    done
    if [ -n "${EXE}" ]; then
        print_info "Starting Enthusia..."
        "${EXE}"
    else
        print_error "Executable not found"
        exit 1
    fi
}

# Main build process
main() {
    print_header
    
    # Check prerequisites
    check_tools
    check_elf
    
    # Run the build process
    run_analyzer
    run_recompiler
    build_cmake
    
    # Summary
    echo ""
    print_section "Build Summary"
    print_success "Build process completed"
    print_info "To run the game:"
    print_info "  cd ${BUILD_DIR}"
    print_info "  ./enthusia_entry"
    print_info ""
    print_info "Or use: ./scripts/build.sh --run"
}

# Parse command line arguments
RUN_GAME=false

for arg in "$@"; do
    case "$arg" in
        --run)
            RUN_GAME=true
            ;;
        --help|-h)
            echo "Usage: $0 [options]"
            echo ""
            echo "Options:"
            echo "  --run    Run the game after building"
            echo "  --help   Show this help message"
            exit 0
            ;;
    esac
done

# Run main build process
main

# Run the game if requested
if [ "${RUN_GAME}" = true ]; then
    run_game
fi

exit 0
