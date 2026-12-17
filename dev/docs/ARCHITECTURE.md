# Architecture technique — mSCUMM

Fork personnel de ScummVM 2026.4.0 en deux applications natives au design **Flat Round Doux** (rayon 10 px, thèmes Sombre et Clair sable, 4 langues FR / EN / ES / IT, sans synchronisation réseau) :
- **macOS (Swift 6 / SwiftUI + AppKit)** : application classique (Dock uniquement), embarquant le moteur ScummVM compilé nativement pour Apple Silicon.
- **Android (Kotlin / Jetpack Compose + NDK `arm64-v8a`)** : application pour tablettes Android (testée sur la **Huion Note E**) (Android 15, écran 8,4" IPS 1920×1200 16:10, Helio G99, stylet PW510 PenTech 3.0 à survol et bouton latéral), dossier jeux `/Games/Scummvm`.

## 1. Arborescence du projet

Conforme à `arborescence.md` (un seul dossier projet, produit à la racine + `dev/`) :

```text
mSCUMM/
├── SCUMMVM/                     # Sources ScummVM 2026.4.0 (fork local)
├── macos/                       # Application macOS SwiftUI (Package.swift + Sources/)
│   ├── Package.swift
│   ├── Sources/
│   │   ├── App/                 # Point d'entrée, NSWindow centrée, AboutWindow, Updater
│   │   ├── Theme/               # Flat Round Doux (rr=10), Sombre & Clair sable, L10n (4 langues)
│   │   ├── Core/                # ScummEngineRunner, ScummIniStore, GameDetector, SaveScanner, Playtime
│   │   └── Views/               # LibraryView, SidebarView, GameDetailView, ScanSheet, SettingsView
│   ├── Resources/               # Localizations (fr/en/es/it), AppIcon.icns, SoundFont
│   └── Tests/                   # Tests unitaires (INI, détection, traductions 4 langues)
├── android/                     # Application Android (tablettes) (Gradle + Kotlin Compose)
│   ├── app/src/main/
│   │   ├── java/fr/stephan/mscumm/
│   │   │   ├── ui/              # Écrans Flat Round Doux (Bibliothèque, Détail, Réglages, À propos)
│   │   │   ├── engine/          # Pont JNI vers libscummvm.so, GameSessionActivity, HUD 16:10
│   │   │   ├── input/           # StylusInputController (PW510 hover, bouton latéral, rejet paume)
│   │   │   └── data/            # ScummIniStore, SaveScanner, StorageScanner (/Games/Scummvm)
│   │   ├── jniLibs/arm64-v8a/   # libscummvm.so (+ libs natives compilées pour arm64-v8a)
│   │   └── res/                 # values, values-fr, values-es, values-it, icônes
│   └── build.gradle.kts
├── maquettes/                   # maquettes.html (3 designs) + maquettes-detail.html (Flat Round Doux)
├── assets/                      # AppIcon 1024 plate + AppIcon.icns + icône dossier bleu nuit
├── build.sh                     # Build macOS prod + .dev (appelé par DEV/_TOOLS/build_all.sh)
├── release.sh                   # Build + notarisation + archive GitHub (sur accord explicite)
├── ETAT.md                      # Suivi d'avancement par étapes
├── README.md
└── dev/
    ├── docs/ARCHITECTURE.md
    ├── tools/
    │   ├── macos/build_scummvm_core.sh       # Compilation arm64 tous moteurs stables -> mscumm-engine
    │   └── android/build_scummvm_android.sh  # Compilation croisée NDK 27.2 arm64-v8a -> libscummvm.so
    ├── work/                    # Hors git : builds intermédiaires, captures de vérification
    └── archives/                # Hors git
```

## 2. Moteur ScummVM 2026.4.0 (fork commun)

- **Moteurs** : tous les moteurs stables (`--enable-all-engines`, hors moteurs instables par défaut) pour couvrir l'ensemble du catalogue ScummVM 2026.4.0.
- **macOS (`dev/tools/macos/build_scummvm_core.sh`)** :
  - Compilation native Apple Silicon (`arm64`) avec SDL2, OpenGL, libpng, libjpeg, freetype, libogg, libvorbis, flac, libmad, fluidsynth, libmpeg2, libtheora, faad2, fribidi.
  - Binaire renommé `mscumm-engine` (évite toute collision de casse APFS avec l'exécutable `mSCUMM` dans `Contents/MacOS/`), dépendances dynamiques relocalisées (`@executable_path/../Frameworks`) et signées par `sign_app.sh`.
  - Données moteur (`gui-icons.dat`, `shaders/`, `translations.dat`, `scummmodern.zip`, `classicmacfonts.dat`, etc.) embarquées dans `Contents/Resources/scummvm-data/`.
- **Android (`dev/tools/android/build_scummvm_android.sh`)** :
  - Compilation croisée `aarch64-linux-android` (`arm64-v8a`) avec Android NDK `27.2.12479018` (`API 31+`, cible Android 15 / API 35).
  - Produit `libscummvm.so` avec le backend officiel `backends/platform/android/` (OpenGL ES 3, Oboe/AAudio/OpenSL ES), enrichi d'un point d'entrée propre pour lancer un jeu donné (`--config=... --savepath=... <target>`) et d'une détection batch depuis la bibliothèque Kotlin.

## 3. Application macOS (Swift 6 / SwiftUI + AppKit)

### Modules & données
- **Identifiants** :
  - Production : `fr.stephan.mscumm` → `~/Applications/Applications Personnelles/mSCUMM.app`
  - Développement : `fr.stephan.mscumm.dev` → données isolées (`~/Library/Application Support/mSCUMM.dev/`), remis à zéro à la demande pour les tests vierges.
- **`ScummIniStore`** : lit et écrit `~/Library/Application Support/mSCUMM/mscumm.ini` au format INI exact de ScummVM (`[scummvm]` global + une section `[<target>]` par jeu). Aucun fichier dans les dossiers de jeux n'est modifié.
- **`GameDetector`** : exécute `mscumm-engine --detect --recursive --path="<dossier>"` en tâche de fond, parse les résultats structurés (id, description, moteur, langue, plateforme, chemin) et propose l'ajout sélectif dans la feuille « Analyser un dossier ».
- **`SaveScanner`** : inspecte `~/Library/Application Support/mSCUMM/Saves` pour associer à chaque cible ses sauvegardes (`<target>.s00`–`s99`, date, description extraite quand disponible) afin d'activer le bouton « Reprendre · Slot N » directement via `--save-slot=N`.
- **`ScummEngineRunner`** : lance `mscumm-engine` avec la configuration isolée (`--config`, `--savepath`, `--extrapath`, `--themepath`, options vidéo/audio du jeu), mesure le temps de jeu local et rafraîchit la liste des sauvegardes à la fermeture.
- **Identité & logo officiel** : intégration du logo officiel complet **ScummVM** (`SCUMMVM/gui/themes/common-svg/logo.svg` / `scummvm_logo.png`) en tête de barre latérale (macOS et Huion Note E) et dans « À propos », et de l'emblème officiel « S » (`SCUMMVM/icons/scummvm.svg`) dans la barre de titre, l'icône d'application plate macOS/Android (sans effet ni ombre, 1024 px puis `.icns` et adaptive icon Android) et l'icône de dossier bleu nuit (`icone_dossier.sh` + iCONIQ).
- **Interface Flat Round Doux** :
  - Fidèle à 100 % à `maquettes/maquettes-detail.html` (rayon 10 px, barre de titre compacte 36 px `NSToolbar` vide + `.ignoresSafeArea(.container, edges: .top)`, lettre `m` colorée `#52d681` / `#1e7a3e`, sombre `#131316` / `#84c2ff` et clair sable `#ece3d0` / `#e78a4e`, sélection par fond neutre sans contour).
  - Fenêtre principale centrée au lancement (`1160 × 720`), fenêtres secondaires (« Réglages », « À propos ») centrées sur la fenêtre principale.
  - Mise à jour automatique GitHub Releases (`Updater.swift` + `UpdateSection` dans Réglages) et « À propos » (`Starbudweiser & Antigravity (Google)`, GPL-3.0, lien `♥ Soutenir le projet`).
  - Présence : Dock uniquement, 4 langues (`fr`, `en`, `es`, `it`).

## 4. Application Android — tablettes (Kotlin / Jetpack Compose)

### Appareil de référence : Huion Note E (Model X50)
- **Écran** : 8,4" IPS mat 1920×1200 (16:10, 270 PPI, 60 Hz, 99 % sRGB).
- **Plateforme** : Android 15, MediaTek Helio G99 (`arm64-v8a`), 6 Go RAM.
- **Stylet** : **PW510 PenTech 3.0** (sans batterie, survol >400 PPS, pointe et extrémité gomme, pas de bouton latéral).
- **Autres appareils** : Android 12 ou plus récent, `arm64-v8a`. Mise en page large (≥ 780 dp : 3 colonnes), moyenne (≥ 520 dp : 2 colonnes, fiche en fenêtre) ou étroite (liste seule, barre latérale et fiche en fenêtres).

### Modules & flux
- **`StorageScanner` (`/Games/Scummvm`)** :
  - Accès direct à `/storage/emulated/0/Games/Scummvm` via permission `MANAGE_EXTERNAL_STORAGE` (accordée en un geste dans Android 15, sans la latence SAF) ; repli SAF disponible si refusée.
  - Sauvegardes locales stockées par défaut dans `/storage/emulated/0/Games/Scummvm/_saves` (lisible et copiable manuellement par câble USB si souhaité).
- **`MainActivity` (Compose Flat Round Doux)** :
  - Reprend la même mise en page 3 colonnes (paysage 16:10) et le même jeu de tokens Flat Round Doux Sombre / Clair sable que la version macOS.
  - Détection des jeux en JNI via le moteur embarqué (`libscummvm.so`), édition de `mscumm.ini`, favoris, filtres moteurs, réglages PW510.
- **`GameSessionActivity` & `StylusInputController`** :
  - Affiche la surface OpenGL ES ScummVM en 4:3 centré dans le 16:10 (soit 1600×1200 au centre + 160 px de marge noire de chaque côté).
  - **Survol PW510 (`ACTION_HOVER_MOVE`, `TOOL_TYPE_STYLUS`)** : déplace le curseur ScummVM en temps réel sans clic.
  - **Pointe posée (`ACTION_DOWN` / `ACTION_UP`)** : clic gauche exact aux coordonnées transformées dans la zone 4:3.
  - **Extrémité gomme (`TOOL_TYPE_ERASER`) ou bouton latéral (`BUTTON_STYLUS_PRIMARY` / `BUTTON_SECONDARY`)** : clic droit (ou Menu F5 / Pause selon le réglage).
  - **Rejet de paume** : bloque tout événement `TOOL_TYPE_FINGER` tant que le stylet est détecté en survol ou contact, plus 350 ms de grâce après levée.
  - **Secours tactile** : 1 doigt = clic gauche, 2 doigts = clic droit, glisser = curseur relatif/direct.
  - **HUD latéral repliable** : logé dans les deux bandes noires 16:10 (PW510, Sauver, Clavier virtuel à gauche ; Menu F5, Masquer HUD, Quitter à droite) — ne recouvre jamais l'image du jeu.
- **Distribution Android** : APK signé localement (`mSCUMM-android-arm64.apk`) installable directement via `adb install` ou copie sur la tablette.

## 5. Plan d'exécution par étapes

1. **Socle macOS SwiftUI** : arborescence, thème Flat Round Doux, 4 langues, écrans Bibliothèque / Scan / Réglages / À propos / Updater, cible `.dev`, tests unitaires.
2. **Moteur ScummVM macOS** : compilation `mscumm-engine` (arm64, tous moteurs stables), intégration dans `mSCUMM.app`, détection + lancement + sauvegardes, vérification par capture comparée à la maquette.
3. **Moteur & Application Android (Huion Note E)** : compilation croisée `libscummvm.so` (`arm64-v8a`, NDK 27.2), application Kotlin/Compose Flat Round Doux, `/Games/Scummvm`, `StylusInputController` PW510, HUD 16:10, génération de l'APK.
4. **Finition & Outillage** : icône plate `mSCUMM` + icône dossier bleu nuit (`icone_dossier.sh` + iCONIQ), `build.sh` / `release.sh` / `build_all.sh mSCUMM`, validation finale.
