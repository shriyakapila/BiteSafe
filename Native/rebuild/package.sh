#!/bin/bash
set -eu
eng=$PWD
src=$1
for sdk in macosx iphonesimulator iphoneos; do
 case "$sdk" in macosx) target=arm64-apple-macos13;; iphonesimulator) target=arm64-apple-ios17.0-simulator;; iphoneos) target=arm64-apple-ios17.0;; esac
 mkdir -p "lib/$sdk"
 xcrun -sdk "$sdk" clang++ -Os -std=c++17 -target "$target" -isysroot "$(xcrun --sdk "$sdk" --show-sdk-path)" -I"$src/include" -I"$eng/tesseract-5.5.0/include" -I"$eng/tess-$sdk/include" -c "$src/MenuOCR.cpp" -o "lib/$sdk/menu.o"
 xcrun libtool -static -no_warning_for_no_symbols -o "lib/$sdk/libBiteSafeOCR.a" "lib/$sdk/menu.o" "$eng/tess-$sdk/libtesseract.a" "$eng/install-$sdk/lib/libleptonica.a"
done
python3 "$src/rebuild/add-neon.py"
xcodebuild -create-xcframework -library lib/iphoneos/libBiteSafeOCR.a -headers "$src/include" -library lib/iphonesimulator/libBiteSafeOCR.a -headers "$src/include" -library lib/macosx/libBiteSafeOCR.a -headers "$src/include" -output "$eng/BiteSafeOCR.xcframework"
