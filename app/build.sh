#!/bin/bash
# Compila Brim e lo installa in ~/Applications (poi lo riavvia).
set -euo pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
command -v xcodegen >/dev/null || { echo "Serve XcodeGen: brew install xcodegen"; exit 1; }
xcodegen generate --quiet
# app universale (Apple e Intel); numero di build sempre nuovo: così macOS sa che il widget è cambiato
if ! xcodebuild -project Brim.xcodeproj -scheme Brim -configuration Release \
     -derivedDataPath build ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO CURRENT_PROJECT_VERSION="$(date +%Y%m%d%H%M%S)" build > build.log 2>&1; then
  grep -E "error:" build.log | sort -u; echo "Compilazione fallita (dettagli in build.log)"; exit 1
fi
grep -E "warning:" build.log | grep -v "appintentsmetadataprocessor" | sort -u || true
APP=build/Build/Products/Release/Brim.app
pkill -x Brim 2>/dev/null && sleep 1 || true
pkill -x BrimWidget 2>/dev/null || true   # macOS tiene in memoria il widget vecchio: lo chiudo
mkdir -p ~/Applications
rm -rf ~/Applications/Brim.app
cp -R "$APP" ~/Applications/
open ~/Applications/Brim.app
echo "Installato in ~/Applications/Brim.app"
