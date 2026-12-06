#!/bin/bash
set -eu
src=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
cd "$work"
curl -fsSL https://codeload.github.com/tesseract-ocr/tesseract/tar.gz/refs/tags/5.5.0 -o tess.tgz
curl -fsSL https://codeload.github.com/DanBloomberg/leptonica/tar.gz/refs/tags/1.85.0 -o lept.tgz
echo "f2fb34ca035b6d087a42875a35a7a5c4155fa9979c6132365b1e5a28ebc3fc11  tess.tgz" | shasum -a 256 -c
echo "c01376bce0379d4ea4bc2ec5d5cbddaa49e2f06f88242619ab8c059e21adf233  lept.tgz" | shasum -a 256 -c
tar xzf tess.tgz
tar xzf lept.tgz
for sdk in macosx iphonesimulator iphoneos; do bash "$src/rebuild/build-slice.sh" "$sdk"; done
bash "$src/rebuild/package.sh" "$src"
echo "Framework built in $work/BiteSafeOCR.xcframework"
