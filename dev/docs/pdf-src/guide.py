"""mSCUMM, document « Guide » (FR | EN)."""
from socle_pdf import *
import socle_pdf

# Le nom « mSCUMM » (majuscules larges) est réduit pour tenir dans la plaque de couverture.
_css = socle_pdf.css
socle_pdf.css = lambda accent, h1=60: _css(accent, min(h1, 50))

d = Doc("guide", ("Guide de l'utilisateur", "User guide"), "cover-guide.jpg")
d.cover(("Les classiques ScummVM sur Mac et sur tablette Android.",
         "The ScummVM classics on Mac and on Android tablets."))
d.toc()

# 1 ---------------------------------------------------------------------------------------------------------------------------
d.opener("1", ("Prise en main", "Getting started"),
         ("mSCUMM range vos jeux d'aventure et les lance avec le moteur ScummVM 2026.4.0.",
          "mSCUMM keeps your adventure games in one library and runs them with the ScummVM 2026.4.0 engine."),
         "start.jpg", ("Démarrer", "Start"))
d.add(title(("Installation", "Installation"), ("Deux appareils, une même bibliothèque", "Two devices, one library")) +
      text("mSCUMM existe en deux versions : une appli Mac pour Apple Silicon et une appli Android pour les tablettes (Android 12 ou plus récent, processeur arm64). Elles ne se synchronisent pas : chaque appareil a ses propres jeux et ses propres sauvegardes.",
           "mSCUMM comes in two versions: a Mac app for Apple Silicon and an Android app for tablets (Android 12 or newer, arm64 processor). They do not sync: each device keeps its own games and saves.") +
      h3(("Sur Mac", "On Mac")) +
      steps([("Télécharger <b>mSCUMM-1.0.11.zip</b> depuis la page des versions du dépôt, puis le décompresser.",
              "Download <b>mSCUMM-1.0.9.zip</b> from the repository releases page, then unzip it."),
             ("Glisser mSCUMM dans le dossier Applications. L'appli est signée et notarisée par Apple.",
              "Drag mSCUMM into the Applications folder. The app is signed and notarized by Apple."),
             ("Au premier lancement, choisir le dossier qui contient vos jeux. mSCUMM les détecte tout seul.",
              "On first launch, pick the folder that holds your games. mSCUMM detects them by itself.")]) +
      h3(("Sur la tablette", "On the tablet")) +
      steps([("Installer <b>mSCUMM-android-arm64.apk</b>. Les versions suivantes arrivent par la mise à jour automatique.",
              "Install <b>mSCUMM-android-arm64.apk</b>. Later versions arrive through automatic updates."),
             ("Copier les jeux dans <code>/Games/Scummvm</code>, un dossier par jeu.",
              "Copy the games into <code>/Games/Scummvm</code>, one folder per game."),
             ("Accorder l'accès aux fichiers, puis toucher « Scanner ».",
              "Grant file access, then tap “Scan”.")]),
      ("Démarrer", "Start"))
d.add(title(("Fenêtre principale", "Main window"), ("La bibliothèque", "The library")) +
      shot("lib", ("Sur Mac : la liste des jeux à gauche, la fiche du jeu choisi à droite.",
                   "On Mac: the game list on the left, the selected game on the right.")) +
      note(("Les jeux ne sont pas fournis. mSCUMM lit vos copies et ne modifie jamais les fichiers d'origine.",
            "Games are not included. mSCUMM reads your own copies and never changes the original files.")),
      ("Démarrer", "Start"))

# 2 ---------------------------------------------------------------------------------------------------------------------------
d.opener("2", ("Bibliothèque et jeux", "Library and games"),
         ("Retrouver un jeu, reprendre où l'on s'était arrêté, régler chaque jeu à sa façon.",
          "Find a game, pick up where you left off, and tune each game its own way."),
         "library.jpg", ("Bibliothèque", "Library"), right=True)
d.add(title(("Retrouver un jeu", "Finding a game"), ("Recherche, filtres et favoris", "Search, filters and favorites")) +
      bullets([("La recherche trouve un titre, un identifiant ou un moteur.", "Search finds a title, an identifier or an engine."),
               ("Les boutons de moteur (SCUMM, SCI, Revolution, Grim, Mohawk) filtrent la liste.", "The engine buttons (SCUMM, SCI, Revolution, Grim, Mohawk) filter the list."),
               ("L'étoile met un jeu en favori ; « Récents » liste les jeux déjà lancés.", "The star marks a favorite; “Recent” lists games you have played."),
               ("Liste ou grille, et tri par dernier lancé, titre ou moteur.", "List or grid, sorted by last played, title or engine.")]) +
      shot("tab-lib", ("Sur la tablette, la même bibliothèque en trois colonnes.", "On the tablet, the same library in three columns.")) +
      note(("Un dossier de jeu supprimé disparaît de la liste au prochain scan.", "A game folder you delete drops out of the list on the next scan.")),
      ("Bibliothèque", "Library"))
d.add(title(("Où j'en étais ?", "Where was I?"), ("Reprendre et régler", "Resume and tune")) +
      text("Quand un jeu a des sauvegardes, le bouton principal reprend la plus récente. Sous la fiche, la carte « Où j'en étais ? » montre en vignettes les cinq dernières salles visitées : un toucher ou un clic relance la partie à cet endroit.",
           "When a game has saves, the main button resumes the latest one. Under the game card, “Where was I?” shows the last five rooms you visited as thumbnails: one tap or click restarts the game there.") +
      shot_side("options",
                "<b>Les options d'un jeu</b> : rendu, mise à l'échelle, menus, son et disques. « Config auto » applique le profil recommandé. Pour un jeu sur plusieurs CD, « Détecter » retrouve les disques voisins.",
                "<b>Game options</b>: video, scaling, menus, sound and discs. “Auto config” applies the recommended profile. For a multi-disc game, “Detect” finds the neighboring discs.", width="78mm"),
      ("Bibliothèque", "Library"))

# 3 ---------------------------------------------------------------------------------------------------------------------------
d.opener("3", ("Rendu et son", "Look and sound"),
         ("Quatre rendus, des shaders et trois synthés pour la musique.",
          "Four looks, shaders and three synthesizers for the music."),
         "render.jpg", ("Rendu", "Look"))
d.add(title(("Rendu mSCUMM", "mSCUMM look"), ("Quatre façons de voir le jeu", "Four ways to see the game")) +
      table((["Rendu", "Effet"], ["Look", "Effect"]),
            [(["Classique", "Pixels nets, comme à l'origine."], ["Classic", "Sharp pixels, as originally drawn."]),
             (["Gouache", "Lissage des escaliers, aplats peints, léger grain de papier."], ["Gouache", "Smoothed stairs, painted flats, a light paper grain."]),
             (["HD-2D", "Lumière vivante : halo des sources claires, ombres froides."], ["HD-2D", "Living light: glow around bright sources, cool shadows."]),
             (["Gouache+", "Les deux ensemble."], ["Gouache+", "Both together."])]) +
      text("La barre de verbes et l'inventaire ne sont jamais retouchés. En mode HD-2D, le shader limite son animation à 30 images par seconde pour rester léger.",
           "The verb bar and inventory are never retouched. In HD-2D mode the shader limits its animation to 30 frames per second to stay light.") +
      shot("reglages-affichage", ("Réglages, onglet Affichage : rendu vidéo, mise à l'échelle, rendu mSCUMM, 4:3.", "Settings, Display tab: video output, scaling, mSCUMM look, 4:3."), width="70mm"),
      ("Rendu", "Look"))
d.add(title(("Son", "Sound"), ("Musique, voix et sous-titres", "Music, voices and subtitles")) +
      bullets([("<b>MT-32 émulé</b> pour la musique d'origine des jeux LucasArts et Sierra. Les ROM MT-32 ne sont pas fournies : mSCUMM les cherche près de vos jeux.",
                "<b>Emulated MT-32</b> for the original LucasArts and Sierra music. MT-32 ROMs are not included: mSCUMM looks for them next to your games."),
               ("<b>FluidSynth</b> avec une banque SoundFont de votre choix.", "<b>FluidSynth</b> with a SoundFont bank of your choice."),
               ("<b>AdLib / OPL</b> pour le son des cartes d'époque.", "<b>AdLib / OPL</b> for period sound-card music."),
               ("Voix et sous-titres : les deux, voix seules ou sous-titres seuls.", "Voices and subtitles: both, voices only or subtitles only.")]) +
      shot("reglages-audio", ("Réglages, onglet Audio.", "Settings, Audio tab."), width="70mm") +
      note(("Les voix restent celles des jeux d'origine : mSCUMM ne double rien.", "Voices stay those of the original games: mSCUMM dubs nothing.")),
      ("Rendu", "Look"))

# 4 ---------------------------------------------------------------------------------------------------------------------------
d.opener("4", ("En jeu", "In the game"),
         ("Changer de rendu en pleine partie, revenir en arrière, jouer au stylet.",
          "Switch looks mid-game, step back, play with the stylus."),
         "play.jpg", ("En jeu", "In game"), right=True)
d.add(title(("Sur Mac", "On Mac"), ("Panneau, souris et retour arrière", "Panel, mouse and rewind")) +
      table((["Geste", "Action"], ["Input", "Action"]),
            [(["⌥ G, ou bouton « précédent » de la souris", "Ouvre le panneau : rendu, scaler, shader, lissage, 4:3, plein écran, menu complet ScummVM."],
              ["⌥ G, or the mouse “back” button", "Opens the panel: look, scaler, shader, filtering, 4:3, full screen, full ScummVM menu."]),
             (["Clic molette", "Équivaut à F5 : menu de sauvegarde du jeu."], ["Middle click", "Same as F5: the game's save menu."]),
             (["⌥ R", "Retour arrière : liste les points de retour en vignettes."], ["⌥ R", "Rewind: lists the return points as thumbnails."])]) +
      text("Les boutons de souris se choisissent dans Réglages, onglet Audio. Un réglage fait dans le panneau vaut pour la partie en cours seulement.",
           "Mouse buttons are chosen in Settings, Audio tab. A change made in the panel applies to the current game only.") +
      h3(("Retour arrière", "Rewind")) +
      text("À chaque changement de salle, mSCUMM garde un point de retour (douze au maximum, au moins trente secondes d'écart). Ils utilisent les emplacements de sauvegarde 88 à 99 et n'effacent jamais vos sauvegardes.",
           "At every room change mSCUMM keeps a return point (twelve at most, at least thirty seconds apart). They use save slots 88 to 99 and never overwrite your saves."),
      ("En jeu", "In game"))
d.add(title(("Sur la tablette", "On the tablet")  , ("Rails latéraux et stylet", "Side rails and stylus")) +
      shot("tab-jeu", ("Les rails latéraux : stylet, rendu, retour, sauvegarde, clavier, menu F5, format, masquer, quitter.",
                       "The side rails: stylus, look, rewind, save, keys, F5 menu, aspect, hide, quit.")) +
      text("Avec un stylet, le curseur suit la pointe en survol et un appui fait un clic gauche. L'extrémité gomme du stylet (ou le bouton latéral, sur un stylet qui en a un) fait un clic droit, ouvre le menu F5 ou met en pause, au choix. Le rejet de paume ignore le doigt tant que le stylet est proche.",
           "With a stylus, the cursor follows the tip on hover and a touch is a left click. The eraser end of the stylus (or the side button, on a stylus that has one) does a right click, opens the F5 menu or pauses, as you choose. Palm rejection ignores fingers while the stylus is near."),
      ("En jeu", "In game"))

d.add(title(("Réglages de la tablette", "Tablet settings"), ("Survol, paume et rails", "Hover, palm and rails")) +
      shot("tab-reglages", ("Réglages de la tablette : survol, gomme du stylet, paume, repli au doigt, rails.", "Tablet settings: hover, stylus eraser, palm, finger fallback, rails.")) +
      bullets([("Les rails latéraux se règlent en visibles, repliés ou masqués. Sur un écran à peine plus large que 4:3, ils démarrent repliés pour ne pas cacher le jeu.", "The side rails can be visible, collapsed or hidden. On a screen barely wider than 4:3 they start collapsed so they do not cover the game."),
               ("Sans stylet, un doigt clique à gauche, deux doigts à droite, et glisser déplace le curseur.", "Without the stylus, one finger left-clicks, two fingers right-click, and dragging moves the cursor.")]),
      ("En jeu", "In game"))

# 5 ---------------------------------------------------------------------------------------------------------------------------
d.opener("5", ("Traduction", "Translation"),
         ("Les textes des jeux anglais passent en français, hors ligne. Les voix ne changent pas.",
          "English game text turns into French, offline. Voices do not change."),
         "translate.jpg", ("Traduction", "Translation"))
d.add(title(("Deux sources", "Two sources"), ("Traduction préparée ou en direct", "Prepared or live translation")) +
      cards([("Préparée", "Un fichier <code>mscumm_fr.tsv</code> placé dans le dossier du jeu fournit les textes déjà traduits. Il existe pour les jeux SCUMM V1 à V6 et pour Gabriel Knight 1.",
              "Prepared", "A <code>mscumm_fr.tsv</code> file placed in the game folder supplies finished translations. It exists for SCUMM V1 to V6 games and for Gabriel Knight 1."),
             ("En direct", "Sans fichier préparé, un traducteur embarqué traduit chaque ligne à l'affichage, sans connexion. Comptez environ 10 ms par ligne sur Mac et 30 ms sur la tablette.",
              "Live", "Without a prepared file, a built-in translator translates each line as it appears, without a connection. Expect about 10 ms per line on Mac and 30 ms on the tablet.")]) +
      bullets([("Le réglage « Traduction en direct » est dans Réglages, onglet Audio, et il est activé par défaut sur un système en français.",
                "The “Live translation” switch is in Settings, Audio tab, and is on by default on a French system."),
               ("Seuls les jeux anglais sont traduits. Un jeu déjà en français, comme Gabriel Knight 2, reste tel quel : désactivez la traduction en direct si le texte paraît retraduit.",
                "Only English games are translated. A game already in French, such as Gabriel Knight 2, stays as is: turn live translation off if the text looks translated twice."),
               ("Les noms propres et les verbes des jeux LucasArts sont traités à part pour rester courts et lisibles.",
                "Proper names and LucasArts verbs are handled separately to stay short and readable.")]) +
      note(("Un texte traduit plus long que la place disponible reste en anglais plutôt que de faire quitter le jeu.",
            "A translation longer than the available space stays in English rather than crash the game.")),
      ("Traduction", "Translation"))

# 6 ---------------------------------------------------------------------------------------------------------------------------
d.opener("6", ("Entretien", "Upkeep"),
         ("Mises à jour, sauvegardes et petits dépannages.", "Updates, saves and quick fixes."),
         "care.jpg", ("Entretien", "Upkeep"), right=True)
d.add(title(("Réglages", "Settings"), ("Mises à jour et dossiers", "Updates and folders")) +
      shot("reglages-general", ("Réglages, onglet Général : thème, langue, dossiers, base de configurations.", "Settings, General tab: theme, language, folders, configuration database."), width="70mm") +
      bullets([("mSCUMM vérifie les versions publiées sur GitHub et installe la nouvelle au moment où aucun jeu ne tourne. Sur Mac, l'appli doit être dans le dossier Applications.",
                "mSCUMM checks the releases published on GitHub and installs the new one when no game is running. On Mac, the app must sit in the Applications folder."),
               ("Les sauvegardes sont dans le dossier choisi dans Réglages. « Ouvrir » le montre dans le Finder.",
                "Saves live in the folder chosen in Settings. “Open” shows it in Finder."),
               ("Un fichier de réglages illisible est mis de côté sous un nom en <code>.corrupt</code> au lieu d'être écrasé.",
                "An unreadable settings file is set aside under a <code>.corrupt</code> name instead of being overwritten.")]),
      ("Entretien", "Upkeep"))
d.add(title(("Dépannage", "Troubleshooting"), ("Quand un jeu ne se lance pas", "When a game will not start")) +
      table((["Constat", "Piste"], ["Symptom", "Try"]),
            [(["Un jeu n'apparaît pas", "Vérifier que son dossier est complet, puis « Analyser le dossier »."], ["A game is missing", "Check its folder is complete, then “Scan folder”."]),
             (["Message « impossible de lancer »", "Ouvrir les options du jeu et « Config auto » ; vérifier le dossier du jeu."], ["“Cannot launch” message", "Open the game options and “Auto config”; check the game folder."]),
             (["Pas de musique MT-32", "Placer les ROM MT-32 près des jeux, ou choisir FluidSynth ou AdLib."], ["No MT-32 music", "Put the MT-32 ROMs next to the games, or choose FluidSynth or AdLib."]),
             (["Mise à jour impossible sur Mac", "Déplacer mSCUMM dans Applications, puis relancer."], ["Update fails on Mac", "Move mSCUMM to Applications, then relaunch."]),
             (["Texte français trop retraduit", "Désactiver la traduction en direct pour ce jeu."], ["French text translated twice", "Turn live translation off for that game."])]) +
      note(("Après une mise à jour, quittez l'appli avec ⌘ Q et relancez-la.", "After an update, quit the app with ⌘ Q and relaunch it.")),
      ("Entretien", "Upkeep"))

# 7 ---------------------------------------------------------------------------------------------------------------------------
d.chapter("7", ("Licence et soutien", "License and support"))
d.add(title(("Licence", "License"), ("Libre et gratuit", "Free and open source")) +
      identity("mSCUMM est fondé sur ScummVM 2026.4.0 et publié sous licence GPL-3.0. Il fait partie du DESKTOP MAC TOOLKIT.",
               "mSCUMM is based on ScummVM 2026.4.0 and released under the GPL-3.0 license. It is part of the DESKTOP MAC TOOLKIT.") +
      text("Le moteur est celui du projet ScummVM. Les modèles de traduction viennent du projet Bergamot (licence MPL-2.0). Aucun jeu ni aucune ROM n'est inclus.",
           "The engine is the ScummVM project's. Translation models come from the Bergamot project (MPL-2.0 license). No game and no ROM is included.") +
      stats([("15", ("jeux détectés dans ce guide", "games detected for this guide")), ("4", ("langues d'interface", "interface languages")),
             ("4", ("rendus mSCUMM", "mSCUMM looks"))]),
      ("Licence", "License"))
