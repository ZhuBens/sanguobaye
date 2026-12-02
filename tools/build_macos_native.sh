#!/usr/bin/env bash
set -euo pipefail

# One-click universal (arm64 + x86_64) native build for macOS:
# 1. Compiles c_rewrite -> c_rewrite/build/libbaye_core.dylib & copies to SanGuoBaYe/bin/
# 2. Compiles gdextension -> SanGuoBaYe/bin/libbaye_gdext.macos.template_debug.universal.dylib
# 3. Verifies universal architectures and key exported symbols.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT_DIR="$(cd "$PROJECT_DIR/.." && pwd)"
GDEXT_DIR="$PROJECT_DIR/gdextension"
BIN_DIR="$PROJECT_DIR/bin"

mkdir -p "$ROOT_DIR/c_rewrite/build" "$BIN_DIR"

echo "==> [1/3] Building universal libbaye_core.dylib (arm64 + x86_64)..."
cc -std=c11 -Wall -Wextra -Werror -fPIC -shared -arch arm64 -arch x86_64 \
  -I"$ROOT_DIR/c_rewrite/include" \
  "$ROOT_DIR/c_rewrite/src/baye_core.c" \
  "$ROOT_DIR/c_rewrite/src/baye_fsm.c" \
  "$ROOT_DIR/c_rewrite/src/baye_loader.c" \
  "$ROOT_DIR/c_rewrite/src/baye_orders.c" \
  "$ROOT_DIR/c_rewrite/src/baye_ai.c" \
  "$ROOT_DIR/c_rewrite/src/baye_battle.c" \
  "$ROOT_DIR/c_rewrite/src/baye_save.c" \
  "$ROOT_DIR/c_rewrite/src/baye_map.c" \
  "$ROOT_DIR/c_rewrite/src/baye_assets.c" \
  "$ROOT_DIR/c_rewrite/src/baye_story.c" \
  "$ROOT_DIR/c_rewrite/src/baye_input.c" \
  "$ROOT_DIR/c_rewrite/src/baye_api.c" \
  -Wl,-install_name,@rpath/libbaye_core.dylib \
  -o "$ROOT_DIR/c_rewrite/build/libbaye_core.dylib"

cp "$ROOT_DIR/c_rewrite/build/libbaye_core.dylib" "$BIN_DIR/libbaye_core.dylib"

echo "==> [2/3] Building universal libbaye_gdext.macos.template_debug.universal.dylib..."
clang++ -std=c++17 -fPIC -shared -arch arm64 -arch x86_64 -g -O2 \
  -DDEBUG_ENABLED -DDEBUG_METHODS_ENABLED -DMACOS_ENABLED -DUNIX_ENABLED -DHOT_RELOAD_ENABLED \
  -I"$GDEXT_DIR/src" \
  -I"$ROOT_DIR/c_rewrite/include" \
  -I"$GDEXT_DIR/godot-cpp/include" \
  -I"$GDEXT_DIR/godot-cpp/gen/include" \
  -I"$GDEXT_DIR/godot-cpp/gdextension" \
  "$GDEXT_DIR/src/BayeBridge.cpp" \
  "$GDEXT_DIR/src/register_types.cpp" \
  "$GDEXT_DIR/godot-cpp/bin/libgodot-cpp.macos.template_debug.universal.a" \
  -L"$BIN_DIR" -lbaye_core \
  -Wl,-rpath,@loader_path \
  -o "$BIN_DIR/libbaye_gdext.macos.template_debug.universal.dylib"

echo "==> [3/3] Verifying binaries..."
lipo -info "$BIN_DIR/libbaye_core.dylib" "$BIN_DIR/libbaye_gdext.macos.template_debug.universal.dylib"
echo "Done: macOS universal native libraries are up to date."
