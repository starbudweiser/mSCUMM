#!/bin/zsh
# Prépare les assets ScummVM pour Android et compile l'APK arm64-v8a pour Huion Note E.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
ANDROID_DIR="$ROOT/android"
SCUMM_SRC="$ROOT/SCUMMVM"
ASSETS="$ANDROID_DIR/app/src/main/assets"

export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"

if [ ! -f "$ANDROID_DIR/app/src/main/jniLibs/arm64-v8a/libscummvm.so" ]; then
  echo "Erreur : libscummvm.so absent. Lancez dev/tools/android/build_scummvm_android.sh." >&2
  exit 1
fi

# Copie la base de configurations optimales canonique
[ -f "$ROOT/database/optimal-configs.json" ] && cp -f "$ROOT/database/optimal-configs.json" "$ASSETS/optimal-configs.json"

# Copie des assets ScummVM + calcul MD5SUMS (format attendu par ScummVM Android)
rm -rf "$ASSETS/assets" "$ASSETS/doc" "$ASSETS/MD5SUMS"
mkdir -p "$ASSETS/assets" "$ASSETS/doc"
cp -R "$SCUMM_SRC/dists/engine-data/"* "$ASSETS/assets/" 2>/dev/null || true
[ -f "$SCUMM_SRC/gui/themes/translations.dat" ] && cp "$SCUMM_SRC/gui/themes/translations.dat" "$ASSETS/assets/"
for dat in gui-icons.dat shaders.dat; do
  cp "$SCUMM_SRC/gui/themes/$dat" "$ASSETS/assets/"
done
[ -f "$SCUMM_SRC/dists/android/android-help.zip" ] && cp "$SCUMM_SRC/dists/android/android-help.zip" "$ASSETS/assets/"
[ -f "$SCUMM_SRC/dists/android/gamepad.svg" ] && cp "$SCUMM_SRC/dists/android/gamepad.svg" "$ASSETS/assets/"
if [ -d "$SCUMM_SRC/gui/themes/shaders" ]; then
  mkdir -p "$ASSETS/assets/shaders"
  cp -R "$SCUMM_SRC/gui/themes/shaders/"* "$ASSETS/assets/shaders/"
fi
# Les .zip du dépôt sont complets, les dossiers du même nom ne le sont pas.
for theme in scummmodern scummremastered; do
  cp "$SCUMM_SRC/gui/themes/$theme.zip" "$ASSETS/assets/"
done
# Traducteur en direct : bibliothèque et modèle (voir dev/tools/traducteur).
mkdir -p "$ASSETS/mt"
cp "$HOME/Modèles IA/Bergamot-en-fr/modele/"* "$ASSETS/mt/"
cp "$ROOT/dev/work/traducteur/android/libmscumm_mt.so" "$ANDROID_DIR/app/src/main/jniLibs/arm64-v8a/"
cp "$SCUMM_SRC/README.md" "$SCUMM_SRC/COPYING" "$ASSETS/doc/" 2>/dev/null || true

(cd "$ASSETS" && find assets doc -type f | sort | while read -r f; do
  md5 -r "$f"
done) > "$ASSETS/MD5SUMS"

cd "$ANDROID_DIR"
gradle assembleRelease --no-daemon

APK_SRC="$ANDROID_DIR/app/build/outputs/apk/release/app-release.apk"
mkdir -p "$ROOT/dev/work/android-out"
cp -f "$APK_SRC" "$ROOT/dev/work/android-out/mSCUMM-android-arm64.apk"
echo "OK : $ROOT/dev/work/android-out/mSCUMM-android-arm64.apk ($(du -h "$ROOT/dev/work/android-out/mSCUMM-android-arm64.apk" | awk '{print $1}'))"
