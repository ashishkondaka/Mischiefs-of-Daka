#!/bin/zsh
# Compiles the engine + headless harness for macOS (incremental, parallel). Usage: Tools/check.sh [output-binary]
set -e
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/AI/Xcode.app/Contents/Developer}
cd "${0:A:h}/.."
OUT=${1:-build/harness}; mkdir -p "${OUT:h}" build/obj
SDK=$(xcrun --sdk macosx --show-sdk-path)
SRC=(Engine/**/*.swift Tools/Harness/*.swift); SRC=(${SRC:#* [0-9].swift})      # skips stray "Name 2.swift" duplicates
{ print '{"": {"swift-dependencies": "build/obj/module.swiftdeps"}'
  for f in $SRC; do n=build/obj/${f:t:r}; print ", \"$f\": {\"object\": \"$n.o\", \"swift-dependencies\": \"$n.swiftdeps\"}"; done
  print '}' } > build/obj/map.json
xcrun swiftc -c -module-name harness -swift-version 6 -default-isolation MainActor -enable-upcoming-feature NonisolatedNonsendingByDefault -enable-upcoming-feature InferIsolatedConformances \
  -O -no-whole-module-optimization -enable-batch-mode -incremental -output-file-map build/obj/map.json -j 10 -target arm64-apple-macos14.0 -sdk "$SDK" $SRC
xcrun swiftc -target arm64-apple-macos14.0 -sdk "$SDK" build/obj/${^SRC:t:r}.o -o "$OUT"
