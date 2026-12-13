#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="dist"
mkdir -p "$OUT_DIR"

echo "=== 1. Running Flutter Tests ==="
flutter pub get
flutter test

echo "=== 2. Building Android APK ==="
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk "$OUT_DIR/Diamond_Lot_Calc_Android.apk"

if [[ "$(uname -s)" == "Darwin" ]]; then
  echo "=== 3. Building macOS App ==="
  flutter build macos --release
  ditto -c -k --sequesterRsrc --keepParent \
    "build/macos/Build/Products/Release/Diamond Lot Calc.app" \
    "$OUT_DIR/Diamond_Lot_Calc_macOS.zip"

  echo "=== 4. Building iOS (Unsigned IPA) ==="
  flutter build ios --release --no-codesign
  rm -rf build/Payload
  mkdir -p build/Payload
  cp -r build/ios/iphoneos/Runner.app build/Payload/
  (cd build && zip -r -y "../$OUT_DIR/Diamond_Lot_Calc_iOS_Unsigned.ipa" Payload)
  rm -rf build/Payload
fi

echo "=== Done! Builds saved in ./$OUT_DIR ==="
ls -lh "$OUT_DIR"

