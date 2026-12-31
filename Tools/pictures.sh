#!/bin/zsh
# Paints the store pictures and the README pictures again from the game as it is now.
# Usage: Tools/pictures.sh <output folder>
#        Tools/pictures.sh <output folder> <views file> [w h scale] [name ...]     tries out other views, and leaves docs/ alone
# The views are in Tools/Pictures/views.txt. Nothing is installed or opened; one graphics run at a time.
set -e
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/AI/Xcode.app/Contents/Developer}
[[ -n $1 ]] || { print "usage: Tools/pictures.sh <output folder>"; exit 1 }
mkdir -p "$1"; OUTPUT=${1:A}; shift
[[ -n $1 ]] && LIST=${1:A} && shift
cd "${0:A:h}/.."
BUILD=build/pictures; mkdir -p $BUILD/obj
SDK=$(xcrun --sdk macosx --show-sdk-path)
# The whole app but its entry point, the pilot that fights in the harness, and the studio.
SRC=(Engine/**/*.swift App/**/*.swift Tools/Harness/FightPilot.swift Tools/Pictures/*.swift); SRC=(${SRC:#* [0-9].swift}); SRC=(${SRC:#App/(TumblewickApp|Rehearsal).swift})
{ print "{\"\": {\"swift-dependencies\": \"$BUILD/obj/module.swiftdeps\"}"
  for f in $SRC; do n=$BUILD/obj/${f:t:r}; print ", \"$f\": {\"object\": \"$n.o\", \"swift-dependencies\": \"$n.swiftdeps\"}"; done
  print '}' } > $BUILD/obj/map.json
xcrun swiftc -c -module-name pictures -swift-version 6 -default-isolation MainActor -enable-upcoming-feature NonisolatedNonsendingByDefault -enable-upcoming-feature InferIsolatedConformances \
  -O -no-whole-module-optimization -enable-batch-mode -incremental -output-file-map $BUILD/obj/map.json -j 4 -target arm64-apple-macos14.0 -sdk "$SDK" $SRC
xcrun swiftc -target arm64-apple-macos14.0 -sdk "$SDK" $BUILD/obj/${^SRC:t:r}.o -o $BUILD/pictures
if [[ -n $LIST ]]; then exec $BUILD/pictures "$LIST" "$OUTPUT" "$@"; fi
$BUILD/pictures Tools/Pictures/views.txt "$OUTPUT"          # stops here and names the view if a moment never came
mv "$OUTPUT"/sheet*.png $BUILD/                                # all eight side by side, for a quick look
# The four of the README: 1600 wide, each under 400 KB.
mkdir -p docs/pictures
for p in 1-lantern-key 5-wind-skiff 6-observatory 7-snuffer; do
  JPG=docs/pictures/${p#*-}.jpg
  for q in 80 72 64 56 48; do sips -s format jpeg -s formatOptions $q --resampleWidth 1600 "$OUTPUT/$p.png" --out $JPG > /dev/null; (( $(stat -f %z $JPG) < 400000 )) && break; done
  print "$JPG  $(( $(stat -f %z $JPG) / 1000 )) KB"
done
print "Eight pictures in $OUTPUT, the contact sheets in $BUILD"
