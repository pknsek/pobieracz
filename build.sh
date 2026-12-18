#!/bin/bash
# Buduje Pobieracz.app (tylko Apple Silicon: M1 i nowsze) z yt-dlp, ffmpeg, ffprobe i deno w środku,
# a potem pakuje do dist/Pobieracz.dmg. Uruchamiane na macOS (GitHub Actions).
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${VERSION:-1.0}"
BUILD="${BUILD:-1}"
MIN_MACOS="13.0"

rm -rf build dist
mkdir -p build dist
APP="dist/Pobieracz.app"
BIN="$APP/Contents/Resources/bin"
mkdir -p "$APP/Contents/MacOS" "$BIN"

fetch() { curl -fsSL --retry 4 --retry-delay 3 -o "$2" "$1"; }

echo "==> Aplikacja (Apple Silicon)"
swiftc -O -target "arm64-apple-macos$MIN_MACOS" -parse-as-library \
  Sources/Pobieracz.swift -o "$APP/Contents/MacOS/Pobieracz"

echo "==> yt-dlp"
fetch https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos "$BIN/yt-dlp"

echo "==> ffmpeg + ffprobe"
for tool in ffmpeg ffprobe; do
  fetch "https://ffmpeg.martin-riedl.de/redirect/latest/macos/arm64/release/$tool.zip" "build/$tool.zip"
  mkdir -p "build/$tool"
  unzip -o -q "build/$tool.zip" -d "build/$tool"
  cp "$(find build/$tool -type f -name "$tool" | head -1)" "$BIN/$tool"
done

echo "==> deno"
fetch "https://github.com/denoland/deno/releases/latest/download/deno-aarch64-apple-darwin.zip" build/deno.zip
unzip -o -q build/deno.zip -d build/deno
cp build/deno/deno "$BIN/deno"

chmod 755 "$BIN"/*

echo "==> Sprawdzam narzędzia"
for f in "$APP/Contents/MacOS/Pobieracz" "$BIN"/*; do lipo -info "$f"; done
"$BIN/yt-dlp" --version
"$BIN/ffmpeg" -hide_banner -version | head -1
"$BIN/ffprobe" -hide_banner -version | head -1
"$BIN/deno" --version | head -1

echo "==> Info.plist"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Pobieracz</string>
  <key>CFBundleDisplayName</key><string>Pobieracz</string>
  <key>CFBundleExecutable</key><string>Pobieracz</string>
  <key>CFBundleIdentifier</key><string>io.github.pknsek.pobieracz</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

echo "==> Ikona"
swiftc -O scripts/icon.swift -o build/icon
build/icon build/icon.png
ICONSET=build/AppIcon.iconset
mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s build/icon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) build/icon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "==> Podpis (ad-hoc)"
codesign --force --sign - "$APP"
codesign --verify --verbose "$APP"

echo "==> DMG (okno: aplikacja → strzałka → Aplikacje)"
swiftc -O scripts/dmg_background.swift -o build/dmg_background
build/dmg_background build/bg.png 1
build/dmg_background build/bg@2x.png 2
tiffutil -cathidpicheck build/bg.png build/bg@2x.png -out build/bg.tiff
python3 -m venv build/venv
build/venv/bin/pip install --quiet dmgbuild
for i in 1 2 3 4 5; do
  build/venv/bin/dmgbuild -s scripts/dmg_settings.py \
    -D app="$APP" -D bg=build/bg.tiff -D icon="$APP/Contents/Resources/AppIcon.icns" \
    "Pobieracz" dist/Pobieracz.dmg && break
  echo "dmgbuild nie wyszedł (próba $i), ponawiam…"; sleep 5
done
ls -lh dist/Pobieracz.dmg
