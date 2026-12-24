#!/bin/sh
set -eu
cd "$(dirname "$0")"
build=.build
app="$build/Blink.app"
mkdir -p "$build/cache" "$app/Contents/MacOS" "$app/Contents/Resources"
export CLANG_MODULE_CACHE_PATH="$PWD/$build/cache"
xcrun swiftc Eye.swift MakeIcon.swift -o "$build/MakeIcon"
"$build/MakeIcon" "$build"
cp "$build/Blink.icns" "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/"
for arch in arm64 x86_64; do
    xcrun swiftc -target "$arch-apple-macosx13.0" -Osize -whole-module-optimization main.swift Editor.swift Eye.swift -o "$build/Blink-$arch"
done
xcrun lipo -create "$build/Blink-arm64" "$build/Blink-x86_64" -output "$app/Contents/MacOS/Blink"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
echo "Built $PWD/$app"
