# État d'avancement — mSCUMM

- [x] Étape 0 : Maquettes comparatives (3 designs Socle) et choix **Flat Round Doux** (rayon 10 px), sans synchronisation, `/Games/Scummvm` sur Huion Note E, logo officiel ScummVM, auteurs `Starbudweiser & Antigravity (Google)`, Dock uniquement.
- [x] Étape 0b : Maquettes détaillées (7 écrans Mac + Huion Note E) + `dev/docs/ARCHITECTURE.md` validés (« go »).
- [x] Étape 1 : Socle projet (`ETAT.md`, `.gitignore`, `README.md`, `.github/FUNDING.yml`, `GEMINI.md`, scripts macOS & Android).
- [x] Étape 2 : Compilation du moteur ScummVM 2026.4.0 macOS `arm64` (tous moteurs stables) → `mscumm-engine` (8 dylibs relocalisées `@loader_path`).
- [x] Étape 3 : Application macOS SwiftUI Flat Round Doux (`mSCUMM` + `mSCUMM Dev`, 4 langues FR/EN/ES/IT, détection `--detect`, sauvegardes, `AboutWindow`, `Updater`, 5 tests unitaires passés).
- [x] Étape 4 : Vérification macOS `.dev` par captures silencieuses Sombre, Clair sable, Réglages et À propos (conformité 100 % maquette).
- [x] Étape 5 : Compilation croisée `libscummvm.so` Android `arm64-v8a` (NDK 27.2, 90+ moteurs stables, AAudio natif Android 15).
- [x] Étape 6 : Application Android Huion Note E (Kotlin / Jetpack Compose Flat Round Doux, `/Games/Scummvm`, `StylusInputController` PW510, HUD 16:10, installée et vérifiée en direct par ADB sur Huion Note E : 11 jeux détectés + lancement validé de Day of the Tentacle en paysage 16:10 + HUD latéral + retour propre).
- [x] Étape 7 : Signature Developer ID + installation locale macOS (`build_all.sh mSCUMM`), icône plate officielle + icône de dossier bleu nuit (`icone_dossier.sh` + iCONIQ).
- [x] Étape 8 : Base de configurations optimales (`database/optimal-configs.json`, 32 jeux exacts + 18 moteurs), auto-détection au lancement et auto-configuration par jeu + mise à jour distante de la base, sur macOS (6/6 tests unitaires + captures `.dev` + `build_all.sh mSCUMM`) et Android Huion Note E (APK installé et vérifié en direct sur les 11 jeux de `/Games/Scummvm`).
- [x] Étape 9 (Vague 1) : Shader portable **Gouache HDR + HD-2D Lumière Vivante** (`shaders/mscumm_hd2d.glsl` + `HD2DPipeline` natif OpenGL / OpenGL ES 3 dans `SCUMMVM`, raccourci live `⌥G` sur macOS et bouton HUD 16:10 sur Huion Note E), **auto-scan complet de dossier sélectionné** (trouve, ajoute et auto-configure automatiquement sur macOS et Huion Note E), et correctif `libSDL3.dylib` sous Developer ID / Hardened Runtime vérifié en exécution réelle (`ScummVM 2026.4.0 · SDL 2.32.74`).
- [x] Version 1.0.1 (2026-12-16) : sous-moteur `monkey4`, dialogues ScummVM Flat Round Doux, option Menus Modernes / Origine, clavier AZERTY, rendus HD-2D / Gouache ajustés, plein écran 4:3 avec HUD, correctifs multi-CD SCI / ISO. Reprise du développement avec Claude Code.
- [x] Version 1.0.2 (2026-12-16) : révélateur d'objets cliquables (SCUMM), shaders Gouache / HD-2D portés de mDOSBOX, mise à jour automatique Android, correctifs thèmes des menus ScummVM et ROM MT-32 sur Mac.
- [x] Version 1.0.3 (2026-12-16) : traduction préparée en français pour les jeux SCUMM V1/V2 (essai sur Maniac Mansion).
- [x] Version 1.0.4 (2026-12-16) : traduction préparée étendue aux jeux SCUMM V3 à V6, lettres accentuées composées ; doublage des voix abandonné.

## Traduction en direct (2026-12-16, publiée en 1.0.5)
- Bergamot + modèle Mozilla en-fr embarqués (`dev/tools/traducteur`), réglage « Traduction en direct ». Sert quand le jeu n'a pas de `mscumm_fr.tsv` (SCUMM en anglais).
- Mesuré : Mac 7 à 13 ms par réplique (0,5 s la première) ; tablette 26 à 36 ms (0,3 s la première).
- Testé sur Atlantis anglais (Mac et tablette). Noms propres conservés ; erreurs de vocabulaire possibles.
- Ensuite : jeux Sierra (GK1, PQ4, GK2), extraction SCI déjà compilée, pas encore lancée.
- Publication : créditer Bergamot (MPL-2.0).
- 1.0.5 (2026-12-16) : publie la traduction en direct et corrige la détection des jeux sur Mac (la liste du moteur, à trois colonnes, était ignorée).
- 1.0.5 contient aussi : fenêtre d'options du jeu entière (boutons toujours visibles), retour à mSCUMM (plus au lanceur ScummVM) après un jeu ou une erreur, retrait des jeux dont le dossier a disparu.

## Sierra (2026-12-16, après la 1.0.5, non publié)
- Traduction SCI32 (fichier ou direct) et accents composés pour les polices sans accents : essayé en direct sur Gabriel Knight 1 (tablette). Qualité en direct inégale.
- Traduction préparée de GK1 (10 981 textes) : `traduire.py … en.txt mscumm_fr.tsv gk1`, résultat dans `dev/work/traduction/gk1`.
- Fenêtre de jeu Mac par défaut réduite (deux tiers de la hauteur d'écran).
- Ensuite : PQ4 et GK2.
- Mac : panneau en jeu (⌥G ou bouton de souris : rendus mSCUMM, scaler, shader, lissage, 4:3, plein écran, menu complet ScummVM) et F5 sur un bouton de souris (réglages). Choix du panneau valables pour la partie en cours. Non publié.
- 1.0.6 (2026-12-17) : publie la traduction Sierra, la fenêtre de jeu réduite, le panneau en jeu et F5 à la souris.
- Rembobinage (jeux Sierra) : point de retour à chaque changement de salle (emplacements 88 à 99), bouton Retour sur la tablette, Alt+R ou panneau en jeu sur Mac. Essayé sur GK1 (tablette). Non publié.
- 1.0.7 (2026-12-17) : publie le rembobinage anti-impasse.
- 1.0.8 (2026-12-17) : « Où j'en étais ? » (fiches Mac et tablette) et rembobinage étendu aux jeux LucasArts. Publié sans essai à l'écran.
- 1.0.9 (2026-12-17) : passage de débogage complet (moteur, Mac, Android), shader HD-2D allégé, accessibilité Mac, clé de signature dédiée et sauvegardée, nouveau logo mSCUMM et écran de démarrage animé.
- Guide PDF FR/EN (21 pages) dans `dev/docs/pdf`, sources `dev/docs/pdf-src`, captures `dev/docs/img`. Joint à la 1.0.9.
- 1.0.10 (2026-12-17) : logo mSCUMM dans les barres latérales, crédit des auteurs complété (Claude Code), guide PDF mis à jour.
- 1.0.11 (2026-12-17) : mise en page Android adaptative (tablettes, pliables, téléphones), stylet à gomme, accent vert pastel, guide PDF neutre.
- 1.0.12 (2026-12-17) : écran de lancement des jeux aux couleurs de mSCUMM (fond sombre, logo), titres de la grille sur deux lignes.
- 1.0.13 (2026-12-17) : logo mSCUMM sur les écrans d'analyse, lanceur ScummVM retiré (bouton « Open engine » supprimé sur Android), fenêtre Mac en 1160×825 par défaut.
- 1.0.14 (2026-12-17) : libellé « Autres » traduit sur Android (FR, EN, ES, IT).
- 1.0.15 (2026-12-18) : au démarrage, la fenêtre est légèrement floutée et assombrie pendant le logo animé ; pied du « m » redessiné (logo animé, logo d'analyse, écran de lancement des jeux) ; la fenêtre Mac retient sa taille ; l'écran d'analyse Android affiche son texte en entier.
- 1.0.16 (2026-12-25) : un jeu détecté en plusieurs variantes dans un même dossier (DOS et Windows, version restaurée) n’apparaît plus qu’une fois.
- 1.0.17 (2026-12-26) : sur tablette, le clavier virtuel devient un tiroir sous le jeu, qui rétrécit au lieu d'être masqué.
