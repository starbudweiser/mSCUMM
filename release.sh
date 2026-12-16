#!/bin/zsh
# Construit, notarise et archive mSCUMM.app (à n'exécuter que sur validation explicite).
set -euo pipefail
cd "$(dirname "$0")"

NO_INSTALL=1 ./build_app.sh
NOTARIZE="/Volumes/OWC 6To/TAF/DEV/_TOOLS/notarize_app.sh"
if [ ! -x "$NOTARIZE" ]; then
  echo "Erreur : $NOTARIZE introuvable." >&2
  exit 1
fi
"$NOTARIZE" "mSCUMM.app"

# L'app agrafée est la copie de _TOOLS/notarized, pas mSCUMM.app du projet.
NOTARIZED="$(dirname "$NOTARIZE")/notarized/mSCUMM.app"
xcrun stapler validate "$NOTARIZED"
VER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$NOTARIZED/Contents/Info.plist")"
mkdir -p dev/work/releases
OUT="dev/work/releases/mSCUMM-${VER}.zip"
rm -f "$OUT"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$NOTARIZED" "$OUT"
echo "Archive notarisée prête : $OUT"
