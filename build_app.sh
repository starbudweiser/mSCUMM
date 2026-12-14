#!/bin/zsh
# Construit « mSCUMM.app » (ou « mSCUMM Dev.app » avec DEV=1), embarque le moteur ScummVM 2026.4.0,
# signe avec Developer ID (sign_app.sh / sign_binary.sh) et installe dans ~/Applications/Applications Personnelles.
set -euo pipefail
cd "$(dirname "$0")"

APP="mSCUMM.app"
if [ -n "${DEV:-}" ]; then
  APP="mSCUMM Dev.app"
  NO_INSTALL=1
fi
DEST="${INSTALL_DIR:-$HOME/Applications/Applications Personnelles}"

mkdir -p /tmp/mscumm-cache/clang /tmp/mscumm-cache/swift
export CLANG_MODULE_CACHE_PATH=/tmp/mscumm-cache/clang
export SWIFTPM_MODULECACHE_OVERRIDE=/tmp/mscumm-cache/swift
export SWIFT_MODULECACHE_PATH=/tmp/mscumm-cache/swift

# Génère l'icône plate officielle si absente
if [ ! -f assets/AppIcon.icns ]; then
  python3 dev/tools/macos/gen_icon.py
fi

# Compile l'application SwiftUI (mode release)
swift build -c release --package-path macos --disable-sandbox --scratch-path /tmp/mscumm-build
BIN="/tmp/mscumm-build/arm64-apple-macosx/release/mSCUMM"
if [ ! -x "$BIN" ]; then
  BIN="$(find /tmp/mscumm-build -type f -name mSCUMM -perm +111 | grep -i release | head -n 1)"
fi
BUNDLE_RES="$(find /tmp/mscumm-build -type d -name '*mSCUMMCore*.bundle' | grep -i release | head -n 1 || true)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/mSCUMM"
chmod +x "$APP/Contents/MacOS/mSCUMM"

# Synchronise la base de configurations optimales canonique
if [ -f database/optimal-configs.json ]; then
  mkdir -p macos/Sources/mSCUMMCore/Resources/Database
  cp -f database/optimal-configs.json macos/Sources/mSCUMMCore/Resources/Database/optimal-configs.json
fi

# Ressources Locales + Logos + Database + bundle SwiftPM
cp -R macos/Sources/mSCUMMCore/Resources/Locales "$APP/Contents/Resources/Locales"
cp -R macos/Sources/mSCUMMCore/Resources/Logos "$APP/Contents/Resources/Logos"
cp -R macos/Sources/mSCUMMCore/Resources/Database "$APP/Contents/Resources/Database"
if [ -n "$BUNDLE_RES" ] && [ -d "$BUNDLE_RES" ]; then
  cp -R "$BUNDLE_RES" "$APP/Contents/Resources/"
fi

# Icône et Info.plist
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp assets/AppIcon-1024.png "$APP/Contents/Resources/AppIcon.png"
cp macos/Resources/Info.plist "$APP/Contents/Info.plist"

if [ -n "${DEV:-}" ]; then
  /usr/libexec/PlistBuddy \
    -c "Set :CFBundleIdentifier fr.stephan.mscumm.dev" \
    -c "Set :CFBundleName mSCUMM Dev" \
    -c "Set :CFBundleDisplayName mSCUMM Dev" \
    "$APP/Contents/Info.plist"
  rm -rf "$HOME/Library/Application Support/mSCUMM Dev"
  defaults delete fr.stephan.mscumm.dev 2>/dev/null || true
fi

# Moteur ScummVM 2026.4.0 embarqué (binaire mscumm-engine + dylibs relocalisées + données)
SIGN_BIN="/Volumes/OWC 6To/TAF/DEV/_TOOLS/sign_binary.sh"
if [ -d dev/work/stage-engine ]; then
  cp -R dev/work/stage-engine "$APP/Contents/Resources/scummvm-engine"
  xattr -cr "$APP/Contents/Resources/scummvm-engine" 2>/dev/null || true
  if [ -z "${SKIP_SIGN:-}" ] && [ -x "$SIGN_BIN" ]; then
    for dylib in "$APP/Contents/Resources/scummvm-engine/MacOS/lib"/*.dylib(N); do
      "$SIGN_BIN" "$dylib" "fr.stephan.mscumm.lib.$(basename "$dylib")"
    done
    "$SIGN_BIN" "$APP/Contents/Resources/scummvm-engine/MacOS/mscumm-engine" "fr.stephan.mscumm.engine"
  fi
else
  echo "Attention : dev/work/stage-engine absent. Lancez dev/tools/macos/stage_engine.sh." >&2
fi

# Signature Developer ID (règle DESKTOP MAC TOOLKIT)
SIGN="/Volumes/OWC 6To/TAF/DEV/_TOOLS/sign_app.sh"
if [ -z "${SKIP_SIGN:-}" ]; then
  if [ -x "$SIGN" ]; then
    SIGN_NO_DEEP=1 "$SIGN" "$APP"
  else
    echo "Erreur : $SIGN introuvable." >&2
    exit 1
  fi
else
  codesign --force --deep --sign - "$APP"
fi

if [ -z "${NO_INSTALL:-}" ]; then
  mkdir -p "$DEST"
  BUSY="$HOME/Library/Application Support/mSCUMM/busy.pid"
  if [ -f "$BUSY" ] && kill -0 "$(cat "$BUSY")" 2>/dev/null && [ -z "${FORCE:-}" ]; then
    echo "Jeu ScummVM en cours : installation annulée ($PWD/$APP prêt)." >&2
    exit 2
  fi
  pkill -x mSCUMM 2>/dev/null || true
  rm -rf "$DEST/$APP"
  cp -R "$APP" "$DEST/$APP"
  echo "Installée : $DEST/$APP"
fi

echo "OK : $APP"
