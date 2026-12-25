#!/usr/bin/env bash
# Builds de escritorio y web de "Lua y la Ultima Chispa".
# Requiere: Godot 4.6.1 en PATH como `godot` y las plantillas de exportacion instaladas.
set -e
GODOT="${GODOT:-godot}"
$GODOT --headless --path . --import || true
$GODOT --headless --path . -- --smoke
$GODOT --headless --path . -- --links
mkdir -p build/linux build/windows build/web build/macos build/android build/ios
$GODOT --headless --path . --export-release "Linux"   build/linux/lua.x86_64
$GODOT --headless --path . --export-release "Windows" build/windows/lua.exe
$GODOT --headless --path . --export-release "Web"     build/web/index.html
$GODOT --headless --path . --export-release "macOS"   build/macos/Lua.zip
$GODOT --headless --path . --export-release "Android" build/android/lua.apk
# iOS solo funciona en macOS con Xcode:
if [[ "$(uname)" == "Darwin" ]]; then
  $GODOT --headless --path . --export-release "iOS" build/ios/Lua.ipa
fi
echo "Listo."
