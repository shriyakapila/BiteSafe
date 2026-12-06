#!/bin/bash
set -eu
sdk="$1"
root="$(pwd)"
prefix="$root/install-$sdk"
opts=(-DCMAKE_BUILD_TYPE=MinSizeRel -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DBUILD_SHARED_LIBS=OFF -DCMAKE_OSX_ARCHITECTURES=arm64 "-DCMAKE_INSTALL_PREFIX=$prefix" "-DCMAKE_OSX_SYSROOT=$(xcrun --sdk "$sdk" --show-sdk-path)")
if [[ "$sdk" != macosx ]]; then opts+=(-DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY); fi
cmake -S leptonica-1.85.0 -B "lept-$sdk" "${opts[@]}" -DENABLE_ZLIB=OFF -DENABLE_PNG=OFF -DENABLE_GIF=OFF -DENABLE_JPEG=OFF -DENABLE_TIFF=OFF -DENABLE_WEBP=OFF -DENABLE_OPENJPEG=OFF
cmake --build "lept-$sdk" --parallel 5
cmake --install "lept-$sdk"
cmake -S tesseract-5.5.0 -B "tess-$sdk" "${opts[@]}" "-DLeptonica_DIR=$prefix/lib/cmake/leptonica" "-DCMAKE_PREFIX_PATH=$prefix" -DBUILD_TRAINING_TOOLS=OFF -DDISABLED_LEGACY_ENGINE=ON -DGRAPHICS_DISABLED=ON -DDISABLE_CURL=ON -DDISABLE_ARCHIVE=ON -DLEPT_TIFF_RESULT=1 -DDISABLE_TIFF=ON -DENABLE_NATIVE=OFF
cmake --build "tess-$sdk" --target libtesseract --parallel 5
