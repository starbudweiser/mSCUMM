# mSCUMM

@GEMINI.md

- Suivi : `ETAT.md`. Architecture : `dev/docs/ARCHITECTURE.md` (son arborescence cite `build.sh`, `build_scummvm_core.sh` et `dev/archives`, qui n'existent pas).
- macOS : `dev/tools/macos/stage_engine.sh`, puis `build_app.sh` (`DEV=1` pour la version de test, qui efface ses données). Tests : `swift test --package-path macos --scratch-path /tmp/mscumm-build`.
- Android : `dev/tools/android/build_scummvm_android.sh` (moteur), `build_apk.sh` (APK). Vérification rapide : `gradle --offline :app:compileDebugKotlin` dans `android/`.
- Dépôt public (`starbudweiser/mSCUMM`) : les ROM de `ressources/` ne doivent jamais être suivies.
- Développé avec Antigravity jusqu'au 2026-12-15, repris avec Claude Code le 2026-12-16.
