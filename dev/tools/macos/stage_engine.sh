#!/bin/zsh
# Empaquette le moteur ScummVM compilé dans dev/work/stage-engine (binaire + dylibs relocalisées + données).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
BUILD="$ROOT/dev/work/build-macos"
STAGE="$ROOT/dev/work/stage-engine"
SCUMM_SRC="$ROOT/SCUMMVM"

if [ ! -x "$BUILD/scummvm" ]; then
  echo "Erreur : $BUILD/scummvm introuvable. Compilez d'abord le moteur." >&2
  exit 1
fi

rm -rf "$STAGE"
mkdir -p "$STAGE/MacOS/lib" "$STAGE/Resources"

cp "$BUILD/scummvm" "$STAGE/MacOS/mscumm-engine"
chmod 755 "$STAGE/MacOS/mscumm-engine"

# Relocalisation récursive des dylibs Homebrew (/opt/homebrew/...) dans MacOS/lib/
python3 - "$STAGE/MacOS/mscumm-engine" "$STAGE/MacOS/lib" << 'PYEOF'
import os, shutil, subprocess, sys

main_bin = sys.argv[1]
lib_dir = sys.argv[2]

def otool_deps(path):
    out = subprocess.check_output(["otool", "-L", path], text=True)
    deps = []
    for line in out.splitlines()[1:]:
        dep = line.strip().split(" ", 1)[0]
        if dep.startswith("/opt/homebrew/") or dep.startswith("/usr/local/") or dep.startswith("@rpath/"):
            deps.append(dep)
    return deps

def resolve_dep(dep, parent_real):
    if dep.startswith("@rpath/"):
        name = dep[len("@rpath/"):]
        for cand in [
            os.path.join(os.path.dirname(parent_real), name),
            f"/opt/homebrew/lib/{name}",
            f"/usr/local/lib/{name}",
        ]:
            if os.path.exists(cand):
                return os.path.realpath(cand)
        return None
    return os.path.realpath(dep) if os.path.exists(dep) else None

copied = {}
queue = [(main_bin, os.path.realpath(main_bin), True)]
seen_files = set()

# Inclut libSDL3.dylib si sdl2-compat est utilisé (chargé par dlopen("@loader_path/libSDL3.dylib"))
sdl3 = "/opt/homebrew/lib/libSDL3.0.dylib"
if not os.path.exists(sdl3):
    sdl3 = "/opt/homebrew/lib/libSDL3.dylib"
if os.path.exists(sdl3):
    dest = os.path.join(lib_dir, "libSDL3.dylib")
    shutil.copy2(os.path.realpath(sdl3), dest)
    os.chmod(dest, 0o755)
    subprocess.check_call(["install_name_tool", "-id", "@loader_path/libSDL3.dylib", dest])
    copied["libSDL3.dylib"] = dest
    queue.append((dest, os.path.realpath(sdl3), False))

subprocess.call(["install_name_tool", "-add_rpath", "@executable_path/lib", main_bin])

while queue:
    target, parent_real, is_main = queue.pop(0)
    if target in seen_files:
        continue
    seen_files.add(target)
    for dep in otool_deps(target):
        real_dep = resolve_dep(dep, parent_real)
        if not real_dep:
            continue
        base = os.path.basename(dep)
        dest = os.path.join(lib_dir, base)
        if base not in copied:
            shutil.copy2(real_dep, dest)
            os.chmod(dest, 0o755)
            subprocess.check_call(["install_name_tool", "-id", f"@loader_path/{base}", dest])
            copied[base] = dest
            queue.append((dest, real_dep, False))
        new_ref = f"@loader_path/lib/{base}" if is_main else f"@loader_path/{base}"
        subprocess.check_call(["install_name_tool", "-change", dep, new_ref, target])

print(f"Relocalisé {len(copied)} bibliothèques dynamiques dans {lib_dir}")
PYEOF

# Données moteur ScummVM (engine-data, themes, translations, shaders)
if [ -d "$SCUMM_SRC/dists/engine-data" ]; then
  cp -R "$SCUMM_SRC/dists/engine-data/"* "$STAGE/Resources/" 2>/dev/null || true
fi
if [ -f "$SCUMM_SRC/gui/themes/translations.dat" ]; then
  cp "$SCUMM_SRC/gui/themes/translations.dat" "$STAGE/Resources/"
fi
if [ -f "$SCUMM_SRC/gui/themes/shaders.dat" ]; then
  cp "$SCUMM_SRC/gui/themes/shaders.dat" "$STAGE/Resources/"
fi
if [ -f "$SCUMM_SRC/gui/themes/gui-icons.dat" ]; then
  cp "$SCUMM_SRC/gui/themes/gui-icons.dat" "$STAGE/Resources/"
fi
# Thèmes : les .zip du dépôt sont complets, les dossiers du même nom ne le sont pas.
for theme in scummmodern scummremastered; do
  cp "$SCUMM_SRC/gui/themes/$theme.zip" "$STAGE/Resources/"
done

# Traducteur en direct : bibliothèque et modèle (voir dev/tools/traducteur).
cp "$ROOT/dev/work/traducteur/mac/libmscumm_mt.dylib" "$STAGE/MacOS/lib/"
mkdir -p "$STAGE/Resources/mt"
cp "$HOME/Modèles IA/Bergamot-en-fr/modele/"* "$STAGE/Resources/mt/"

# Signature locale temporaire (remplacée par Developer ID dans build_app.sh)
for dylib in "$STAGE/MacOS/lib"/*.dylib(N); do
  codesign --force --sign - "$dylib" 2>/dev/null || true
done
codesign --force --sign - "$STAGE/MacOS/mscumm-engine" 2>/dev/null || true

# Vérification des liaisons dynamiques (aucune référence Homebrew restante)
otool -L "$STAGE/MacOS/mscumm-engine"
echo "OK : $STAGE"
