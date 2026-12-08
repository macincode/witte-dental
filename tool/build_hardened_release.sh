#!/usr/bin/env bash
set -euo pipefail

# Hardened release build commands with Dart code obfuscation + split debug symbols
TARGET="${1:-all}"

case "$TARGET" in
  android)
    flutter build apk --release \
      --obfuscate \
      --split-debug-info=build/app/outputs/symbols/android
    ;;
  appbundle)
    flutter build appbundle --release \
      --obfuscate \
      --split-debug-info=build/app/outputs/symbols/android
    ;;
  ios)
    flutter build ipa --release \
      --obfuscate \
      --split-debug-info=build/app/outputs/symbols/ios
    ;;
  all)
    flutter build apk --release \
      --obfuscate \
      --split-debug-info=build/app/outputs/symbols/android
    flutter build ipa --release \
      --obfuscate \
      --split-debug-info=build/app/outputs/symbols/ios
    ;;
  *)
    echo "Usage: $0 [android|appbundle|ios|all]"
    exit 1
    ;;
esac
