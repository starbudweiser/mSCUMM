#!/bin/zsh
# Récupère Bergamot (MPL-2.0) et applique les retouches nécessaires aux compilateurs récents.
set -euo pipefail
B="$HOME/Modèles IA/Bergamot-en-fr"
mkdir -p "$B" && cd "$B"
[ -d bergamot-translator ] || git clone --recursive --depth 1 --shallow-submodules https://github.com/browsermt/bergamot-translator.git
M=bergamot-translator/3rd_party/marian-dev
sed -i '' 's/constexpr unicode_script::ScriptType kAnyType =/const unicode_script::ScriptType kAnyType =/' $M/src/3rd_party/sentencepiece/src/trainer_interface.cc
sed -i '' 's/ -Werror;/ /' $M/CMakeLists.txt
sed -i '' 's|^#        define fdopen(fd,mode) NULL /\* No fdopen() \*/$|/* fdopen existe sur macOS */|' $M/src/3rd_party/zlib/zutil.h
echo "Modèle : fichiers en-fr de Mozilla (translations-models) à placer dans $B/modele"
