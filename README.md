# mSCUMM

Personal fork and native launcher for ScummVM 2026.4.0, built for macOS (SwiftUI) and Android tablets (Android 12 or newer, arm64-v8a, stylus support).

## About

mSCUMM is a native macOS and Android frontend wrapping a personal build of ScummVM 2026.4.0 with all stable engines.

- **Authors**: Starbudweiser & Antigravity (Google)
- **License**: GPL-3.0. © 2026 Starbudweiser. Part of the DESKTOP MAC TOOLKIT.
- **Disclaimer**: Provided as is, without warranty.
- **Origin**: Based on ScummVM 2026.4.0, without affiliation with the ScummVM team.
- **In-app**: Open **mSCUMM → About mSCUMM** from the menu bar.

## Fonctionnalités

### macOS (Swift 6 / SwiftUI)
- Interface **Flat Round Doux** (rayon 10 px), thèmes **Sombre** et **Clair sable**, 4 langues (français, anglais, espagnol, italien).
- Moteur **ScummVM 2026.4.0** compilé nativement pour Apple Silicon (`arm64`, tous les moteurs stables) embarqué dans `mSCUMM.app`.
- Détection récursive des jeux via le moteur intégré (`--detect`), lecture/écriture de `mscumm.ini`, reprise directe sur un emplacement de sauvegarde, réglages globaux et par jeu (OpenGL, pixels nets / CRT, 4:3, MT-32 / FluidSynth / AdLib).
- Auto-détection au lancement, auto-scan immédiat dès la sélection d'un dossier et configuration automatique par jeu via la base de profils optimaux (`database/optimal-configs.json` : 32 titres exacts + 18 profils moteurs), avec bouton `Config auto`, optimisation globale et mise à jour distante de la base.
- Rendu inédit **Gouache HDR + HD-2D Lumière Vivante** (`shaders/mscumm_hd2d.glsl`, intégré nativement au pipeline OpenGL de `SCUMMVM`) : dédithering chromatique directionnel, normales de surface, détection multi-sources de lumières émissives avec bloom, micro-parallaxe au curseur et profondeur de champ hors zone UI (au choix dans le panneau en jeu).
- Mises à jour automatiques vérifiées par signature Developer ID (GitHub Releases).

- Révélateur d'objets cliquables pour les jeux SCUMM (`⌥O` sur Mac, bouton `Objets` sur la tablette).
- Traduction française préparée d'avance pour les jeux SCUMM jusqu'à la version 6 (essayée sur *Maniac Mansion* et *Fate of Atlantis*) : un fichier `mscumm_fr.tsv` dans le dossier du jeu, produit avec `dev/tools/traduction/traduire.py` à partir de l'export ScummTR.

- Traduction en direct, sur Mac et tablette : un jeu SCUMM ou Sierra (SCI32) en anglais sans `mscumm_fr.tsv` est traduit en français pendant la partie, hors ligne. La qualité reste inférieure à celle d'un fichier préparé. Elle s'active dans les réglages.
  Elle utilise [Bergamot](https://github.com/browsermt/bergamot-translator) et un modèle anglais-français de Mozilla (MPL-2.0). `dev/tools/traducteur` contient ce qu'il faut pour les compiler.

- Jeux Sierra SCI32 : traduction préparée avec `traduire.py` à partir des textes extraits par le moteur (essayée sur *Gabriel Knight*), lettres accentuées dessinées par mSCUMM.
- Sur Mac, en pleine partie : `⌥G` ou un bouton de souris ouvre les réglages (rendu mSCUMM, scaler, shader, lissage, 4:3, plein écran, menu complet de ScummVM), et un bouton de souris peut envoyer F5.

- « Où j'en étais ? » : la fiche d'un jeu montre les dernières salles vues, et un clic reprend à cet endroit.
- Rembobinage anti-impasse pour les jeux Sierra et LucasArts : un point de retour à chaque changement de salle (les 12 derniers, emplacements de sauvegarde 88 à 99). Bouton `Retour` sur la tablette, `⌥R` ou le panneau en jeu sur Mac.

### Android — tablettes (Kotlin / Jetpack Compose + NDK `arm64-v8a`)
- Mise à jour automatique depuis les releases GitHub.
- Moteur natif `libscummvm.so` compilé pour `arm64-v8a` avec audio **AAudio** natif Android 15 et OpenGL ES 3.
- Lecture locale directe de `/Games/Scummvm` (sauvegardes dans `/Games/Scummvm/_saves`), détection automatique des nouveaux dossiers au lancement et application automatique des configurations optimales depuis `optimal-configs.json` (avec mise à jour distante à la demande dans Réglages). Aucune synchronisation des jeux ni des sauvegardes.
- Mise en page adaptative : trois colonnes sur tablette large, deux colonnes sur tablette moyenne, liste seule avec fiche en fenêtre sur téléphone ou écran étroit.
- Prise en charge du stylet : curseur au survol sans appui, pointe = clic gauche, extrémité gomme (ou bouton latéral d'un stylet qui en a un) = action configurable (clic droit, Menu F5 ou Pause), rejet de paume actif (fenêtre de grâce 350 ms) et secours tactile.
- Barres rapides repliables logées dans les marges noires autour des jeux 4:3 (repliées d'office si l'écran est à peine plus large que 4:3), avec **bascule à chaud du rendu** (`Classique` / `Gouache` / `HD-2D` / `Gouache+`) en cours de partie via OpenGL ES 3.

## Documentation

- Guide de l'utilisateur, français et anglais côte à côte : [`dev/docs/pdf/mSCUMM-guide-FR-EN.pdf`](dev/docs/pdf/mSCUMM-guide-FR-EN.pdf). Sources dans `dev/docs/pdf-src`, générées avec le modèle PDF de Socle.
- User guide, French and English side by side: same file.
- Architecture : [`dev/docs/ARCHITECTURE.md`](dev/docs/ARCHITECTURE.md). Idées et pistes : [`dev/docs/IDEES.md`](dev/docs/IDEES.md).
- Logo et écran de démarrage : `dev/tools/logo/make_logo.py`.

## Compilation

```sh
# macOS : moteur + application (prod ou .dev)
./dev/tools/macos/stage_engine.sh
./build_app.sh          # production -> ~/Applications/Applications Personnelles/mSCUMM.app
DEV=1 ./build_app.sh    # édition de test vierge -> mSCUMM Dev.app

# Android (tablettes) : libscummvm.so + APK arm64-v8a
./dev/tools/android/build_scummvm_android.sh
./dev/tools/android/build_apk.sh
adb install -r dev/work/android-out/mSCUMM-android-arm64.apk
```

## Support / Soutenir

Si ce projet vous est utile : [♥ Soutenir le projet sur GitHub Sponsors](https://github.com/sponsors/starbudweiser).
