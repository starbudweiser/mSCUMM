package fr.stephan.mscumm.data

import android.content.Context
import android.content.SharedPreferences
import java.io.File

class ScummIniStore(private val context: Context) {
    private val prefs: SharedPreferences =
        context.getSharedPreferences("mscumm_prefs", Context.MODE_PRIVATE)

    fun activeIniFile(): File {
        val ext = HuionPaths.iniFile
        if (HuionPaths.gamesDir.exists() && HuionPaths.gamesDir.canWrite()) {
            return ext
        }
        val fallbackDir = context.getExternalFilesDir(null) ?: context.filesDir
        return File(fallbackDir, "mscumm.ini")
    }

    fun activeSavesDir(): File {
        val ext = HuionPaths.savesDir
        if (HuionPaths.gamesDir.exists() && HuionPaths.gamesDir.canWrite()) {
            ext.mkdirs()
            return ext
        }
        val fallback = File(context.getExternalFilesDir(null) ?: context.filesDir, "saves")
        fallback.mkdirs()
        return fallback
    }

    fun activeGamesDir(p: HuionPrefs = loadPrefs()): File {
        val chosen = File(p.gamesDirPath)
        if (chosen.exists() && chosen.isDirectory) return chosen
        return HuionPaths.gamesDir
    }

    /** Rendu et 4:3 se règlent aussi depuis le jeu (autre processus) : l'ini fait foi. */
    private fun iniGlobal(key: String): String? = try {
        val f = activeIniFile()
        if (f.exists()) parseIni(f.readText())["scummvm"]?.get(key) else null
    } catch (_: Exception) { null }

    fun loadPrefs(): HuionPrefs = HuionPrefs(
        stylusHover = prefs.getBoolean("stylus_hover", true),
        stylusSideAction = StylusSideAction.fromKey(prefs.getString("stylus_side", null)),
        palmRejection = prefs.getBoolean("palm_rejection", true),
        touchFallback = prefs.getBoolean("touch_fallback", true),
        hudMode = HudMode.fromKey(prefs.getString("hud_mode", null)),
        themeMode = ThemeMode.fromKey(prefs.getString("theme_mode", null)),
        renderMode = RenderMode.fromKey(iniGlobal("mscumm_render_mode") ?: prefs.getString("render_mode", null)),
        scaler = prefs.getString("scaler", "normal") ?: "normal",
        scaleFactor = prefs.getInt("scale_factor", 1),
        shader = prefs.getString("shader", "") ?: "",
        gamesDirPath = prefs.getString("games_dir_path", HuionPaths.GAMES_DIR_PATH) ?: HuionPaths.GAMES_DIR_PATH,
        sharpPixels = prefs.getBoolean("sharp_pixels", true),
        aspectRatio43 = iniGlobal("aspect_ratio")?.let { it == "true" } ?: prefs.getBoolean("aspect_43", true),
        autoDetectOnLaunch = prefs.getBoolean("auto_detect", true),
        autoConfigureOnDetect = prefs.getBoolean("auto_config", true),
        modernGameMenus = prefs.getBoolean("modern_game_menus", true),
        liveTranslation = prefs.getBoolean("live_translation", java.util.Locale.getDefault().language == "fr")
    )

    fun savePrefs(p: HuionPrefs) {
        prefs.edit()
            .putBoolean("stylus_hover", p.stylusHover)
            .putString("stylus_side", p.stylusSideAction.key)
            .putBoolean("palm_rejection", p.palmRejection)
            .putBoolean("touch_fallback", p.touchFallback)
            .putString("hud_mode", p.hudMode.key)
            .putString("theme_mode", p.themeMode.key)
            .putString("render_mode", p.renderMode.key)
            .putString("scaler", p.scaler)
            .putInt("scale_factor", p.scaleFactor)
            .putString("shader", p.shader)
            .putString("games_dir_path", p.gamesDirPath)
            .putBoolean("sharp_pixels", p.sharpPixels)
            .putBoolean("aspect_43", p.aspectRatio43)
            .putBoolean("auto_detect", p.autoDetectOnLaunch)
            .putBoolean("auto_config", p.autoConfigureOnDetect)
            .putBoolean("modern_game_menus", p.modernGameMenus)
            .putBoolean("live_translation", p.liveTranslation)
            .apply()
        syncGlobalsToIni(p)
    }

    fun isFavorite(target: String): Boolean = prefs.getBoolean("fav_$target", false)

    fun toggleFavorite(target: String): Boolean {
        val next = !isFavorite(target)
        prefs.edit().putBoolean("fav_$target", next).apply()
        return next
    }

    fun markPlayed(target: String) {
        prefs.edit().putLong("played_$target", System.currentTimeMillis()).apply()
    }

    fun loadGames(): List<ScummGame> {
        val file = activeIniFile()
        if (!file.exists()) {
            try {
                syncGlobalsToIni(loadPrefs())
            } catch (_: Exception) {
            }
            return emptyList()
        }
        if (!file.canRead()) return emptyList()
        val sections = try {
            parseIni(file.readText())
        } catch (_: Exception) {
            return emptyList()
        }
        // Retire les jeux dont le dossier a disparu (sauf si le dossier des jeux est illisible).
        val root = activeGamesDir()
        if (!root.list().isNullOrEmpty()) {
            val gone = sections.filter { (sec, kv) ->
                val path = kv["path"]
                sec != "scummvm" && sec != "cloud" && path != null &&
                    path.startsWith(root.absolutePath + "/") && !File(path).exists()
            }.keys.toList()
            if (gone.isNotEmpty() && file.canWrite()) {
                gone.forEach { sections.remove(it) }
                writeIni(file, sections)
            }
        }
        val savesDir = activeSavesDir()
        val games = mutableListOf<ScummGame>()
        for ((sec, kv) in sections) {
            if (sec == "scummvm" || sec == "cloud") continue
            val path = kv["path"] ?: continue
            if (path.isBlank()) continue
            val engineId = kv["engineid"] ?: kv["gameid"] ?: "scumm"
            val gameId = kv["gameid"] ?: sec
            val title = kv["description"] ?: sec
            val lang = (kv["language"] ?: "en").uppercase()
            val platform = (kv["platform"] ?: "dos").uppercase()
            val extra = kv["extra"] ?: ""
            games.add(
                ScummGame(
                    target = sec,
                    engineId = engineId,
                    gameId = gameId,
                    title = title,
                    path = path,
                    language = lang,
                    platform = platform,
                    extra = extra,
                    isFavorite = isFavorite(sec),
                    lastPlayedMs = prefs.getLong("played_$sec", 0L),
                    autoConfigured = kv["mscumm_autoconfig"] == "true",
                    musicDriver = kv["music_driver"] ?: "auto",
                    aspectRatio43 = kv["aspect_ratio"]?.let { it == "true" } ?: true,
                    originalGui = when {
                        engineId.equals("scumm", ignoreCase = true) -> kv["original_gui"]?.let { it == "true" }
                        engineId.lowercase() in setOf(
                            "sci", "agi", "sherlock", "groovie", "dreamweb", "neverhood",
                            "drascula", "nancy", "trecision", "toltecs", "cine", "ultima",
                            "zvision", "tot", "waynesworld"
                        ) -> kv["originalsaveload"]?.let { it == "true" }
                        else -> null
                    },
                    cdPaths = kv["cd_paths"]?.split('|')?.map { it.trim() }?.filter { it.isNotEmpty() } ?: emptyList(),
                    saves = scanSaves(sec, savesDir),
                    views = scanViews(sec, savesDir)
                )
            )
        }
        // Un même jeu en plusieurs variantes dans un dossier (DOS, Windows, version restaurée) : une seule
        // entrée. La variante déjà jouée l'emporte (ses sauvegardes), puis français, Windows, version d'origine.
        return games
            .groupBy { "${File(it.path).absolutePath}::${it.engineId.lowercase()}:${it.gameId.lowercase().replace("-final", "")}" }
            .map { (_, variants) ->
                variants.maxWith(compareBy<ScummGame> { it.lastPlayedMs }.thenBy {
                    (if (it.language.startsWith("FR")) 4 else 0) +
                        (if (it.platform.startsWith("WIN")) 2 else 0) +
                        (if (it.gameId.lowercase().endsWith("-final")) 0 else 1)
                })
            }
    }

    /** Vérifie si le dossier des jeux contient de nouveaux sous-dossiers non encore présents dans mscumm.ini. */
    fun hasNewGameFolders(): Boolean {
        val dir = activeGamesDir()
        if (!dir.exists() || !dir.canRead()) return false
        val subdirs = dir.listFiles()?.filter { it.isDirectory && !it.name.startsWith("_") && !it.name.startsWith(".") }
            ?: return false
        if (subdirs.isEmpty()) return false
        val knownPaths = loadGames().map { File(it.path).absolutePath }.toSet()
        return subdirs.any { sub ->
            val subAbs = sub.absolutePath
            knownPaths.none { it == subAbs || it.startsWith("$subAbs/") }
        }
    }

    fun mt32RomDir(): File? {
        val games = activeGamesDir()
        val candidates = listOf(
            File(games, "_roms"),
            games,
            File(HuionPaths.gamesDir, "_roms"),
            HuionPaths.gamesDir
        )
        for (dir in candidates) {
            if (!dir.exists() || !dir.isDirectory) continue
            val hasMt32 = File(dir, "MT32_CONTROL.ROM").isFile && File(dir, "MT32_PCM.ROM").isFile
            val hasCm32 = File(dir, "CM32L_CONTROL.ROM").isFile && File(dir, "CM32L_PCM.ROM").isFile
            if (hasMt32 || hasCm32) return dir
        }
        return null
    }

    /** Applique la configuration optimale à un jeu précis dans mscumm.ini. */
    fun applyOptimalConfig(target: String, db: OptimalConfigDatabase): OptimalMatch? {
        val file = activeIniFile()
        if (!file.exists()) return null
        val sections = parseIni(file.readText())
        val kv = sections[target] ?: return null
        val engineId = kv["engineid"] ?: kv["gameid"] ?: "scumm"
        val gameId = kv["gameid"] ?: target
        val match = db.resolve(engineId, gameId)
        db.applyToIniSection(kv, match)
        if (kv["music_driver"] == "mt32" && mt32RomDir() == null) {
            kv["music_driver"] = "auto"
        }
        writeIni(file, sections)
        return match
    }

    /** Applique la configuration optimale à tous les jeux (ou uniquement aux jeux nouvellement détectés). */
    fun applyOptimalConfigToAll(db: OptimalConfigDatabase, onlyUnconfigured: Boolean = false): Int {
        val file = activeIniFile()
        if (!file.exists()) return 0
        val sections = parseIni(file.readText())
        val hasMt32 = mt32RomDir() != null
        var count = 0
        for ((sec, kv) in sections) {
            if (sec == "scummvm" || sec == "cloud") continue
            if (kv["path"].isNullOrBlank()) continue
            if (onlyUnconfigured && kv["mscumm_autoconfig"] == "true") continue
            val engineId = kv["engineid"] ?: kv["gameid"] ?: "scumm"
            val gameId = kv["gameid"] ?: sec
            val match = db.resolve(engineId, gameId)
            db.applyToIniSection(kv, match)
            if (kv["music_driver"] == "mt32" && !hasMt32) {
                kv["music_driver"] = "auto"
            }
            count++
        }
        if (count > 0) {
            writeIni(file, sections)
        }
        return count
    }

    fun updateCdPaths(target: String, paths: List<String>) {
        val file = activeIniFile()
        if (!file.exists()) return
        val sections = parseIni(file.readText())
        val kv = sections[target] ?: return
        val cleaned = paths.map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        if (cleaned.isEmpty()) {
            kv.remove("cd_paths")
        } else {
            kv["cd_paths"] = cleaned.joinToString("|")
        }
        writeIni(file, sections)
    }

    fun discoverMultiCdPaths(gameDirPath: String): List<String> {
        val dir = File(gameDirPath)
        if (!dir.exists() || !dir.isDirectory) return emptyList()
        val roots = mutableListOf(dir)
        val dirLower = dir.name.lowercase()
        if (dirLower.startsWith("cd1") || dirLower.startsWith("disc1")) {
            dir.parentFile?.let { if (it.isDirectory) roots.add(it) }
        }
        val found = linkedSetOf<File>()
        for (root in roots) {
            val children = root.listFiles() ?: continue
            for (f in children) {
                val lower = f.name.lowercase()
                if ((f.isDirectory && (lower.startsWith("cd") || lower.startsWith("disc"))) ||
                    (f.isFile && (lower.endsWith(".iso") || lower.endsWith(".bin")))
                ) {
                    found.add(f)
                }
            }
        }
        return found
            .sortedBy { it.name.lowercase() }
            .map { it.absolutePath }
    }

    /** Copie le modèle de traduction de l'APK vers un vrai dossier (le moteur lit des fichiers). */
    private fun translatorDir(): String {
        val target = File(context.filesDir, "mt")
        return try {
            target.mkdirs()
            for (name in context.assets.list("mt").orEmpty()) {
                val out = File(target, name)
                val size = context.assets.openFd("mt/$name").use { it.length }
                if (out.length() != size) context.assets.open("mt/$name").use { input -> out.outputStream().use { input.copyTo(it) } }
            }
            target.absolutePath
        } catch (_: java.io.IOException) {
            ""
        }
    }

    fun syncGlobalsToIni(p: HuionPrefs) {
        val file = activeIniFile()
        file.parentFile?.mkdirs()
        val sections = if (file.exists()) parseIni(file.readText()) else linkedMapOf()
        val global = sections.getOrPut("scummvm") { linkedMapOf() }
        global["versioninfo"] = "2026.4.0"
        global["mscumm_ui_lang"] = java.util.Locale.getDefault().language.takeIf { it in setOf("fr", "en", "es", "it") } ?: "en"
        global["mscumm_mt_dir"] = if (p.liveTranslation) translatorDir() else ""
        global["savepath"] = activeSavesDir().absolutePath
        global["filtering"] = if (p.sharpPixels) "false" else "true"
        global["mscumm_render_mode"] = p.renderMode.key
        global["scaler"] = p.scaler
        global["scale_factor"] = p.scaleFactor.toString()
        if (p.shader.isNotEmpty()) {
            global["shader"] = p.shader
        } else {
            global.remove("shader")
        }
        global["aspect_ratio"] = if (p.aspectRatio43) "true" else "false"
        val origGuiVal = if (p.modernGameMenus) "false" else "true"
        global["original_gui"] = origGuiVal
        global["originalsaveload"] = origGuiVal
        global["touchpad_mouse_mode"] = "false"
        global["onscreen_control"] = "false"
        global["android_saf_dialog_shown"] = "true"
        global["rotation_mode"] = "1"
        global["gui_theme"] = "scummmodern"
        global["gui_scale"] = "200"
        global.putIfAbsent("music_volume", "256")
        global.putIfAbsent("sfx_volume", "256")
        global.putIfAbsent("speech_volume", "256")
        if ((global["music_volume"]?.toIntOrNull() ?: 0) <= 192) global["music_volume"] = "256"
        if ((global["sfx_volume"]?.toIntOrNull() ?: 0) <= 192) global["sfx_volume"] = "256"
        if ((global["speech_volume"]?.toIntOrNull() ?: 0) <= 192) global["speech_volume"] = "256"
        if ((global["midi_gain"]?.toIntOrNull() ?: 0) <= 100) global["midi_gain"] = "240"
        for ((sec, kv) in sections) {
            if (sec == "scummvm" || sec == "cloud") continue
            if ((kv["music_volume"]?.toIntOrNull() ?: 256) <= 192) kv["music_volume"] = "256"
            if ((kv["sfx_volume"]?.toIntOrNull() ?: 256) <= 192) kv["sfx_volume"] = "256"
            if ((kv["speech_volume"]?.toIntOrNull() ?: 256) <= 192) kv["speech_volume"] = "256"
            val eng = (kv["engineid"] ?: kv["gameid"] ?: "").lowercase()
            val menuKey = when {
                eng == "scumm" -> "original_gui"
                eng in setOf(
                    "sci", "agi", "sherlock", "groovie", "dreamweb", "neverhood",
                    "drascula", "nancy", "trecision", "toltecs", "cine", "ultima",
                    "zvision", "tot", "waynesworld"
                ) -> "originalsaveload"
                else -> null
            }
            if (menuKey != null && !kv.containsKey(menuKey)) {
                kv[menuKey] = origGuiVal
            }
        }
        val romDir = mt32RomDir()
        if (romDir != null) {
            global["extrapath"] = romDir.absolutePath
        } else {
            for ((sec, kv) in sections) {
                if (sec == "scummvm" || sec == "cloud") continue
                if (kv["music_driver"] == "mt32") {
                    kv["music_driver"] = "auto"
                }
            }
        }
        writeIni(file, sections)
    }

    /** « Où j'en étais ? » : images « cible.vueNN.bmp » écrites par le moteur à chaque salle. */
    private fun scanViews(target: String, dir: File): List<GameSaveSlot> {
        val prefix = "${target.lowercase()}.vue"
        return (dir.listFiles() ?: emptyArray()).mapNotNull { f ->
            val name = f.name.lowercase()
            if (!name.startsWith(prefix) || !name.endsWith(".bmp")) return@mapNotNull null
            val slot = name.removePrefix(prefix).removeSuffix(".bmp").toIntOrNull() ?: return@mapNotNull null
            GameSaveSlot(slot = slot, name = "", modifiedAtMs = f.lastModified(), file = f)
        }.sortedByDescending { it.modifiedAtMs }.take(5)
    }

    private fun scanSaves(target: String, dir: File): List<GameSaveSlot> {
        val files = dir.listFiles() ?: return emptyList()
        val prefix = "${target.lowercase()}."
        val slots = mutableListOf<GameSaveSlot>()
        for (f in files) {
            if (!f.isFile) continue
            val lower = f.name.lowercase()
            if (!lower.startsWith(prefix)) continue
            val ext = lower.removePrefix(prefix)
            val slot = when {
                ext.startsWith("s") -> ext.drop(1).toIntOrNull()
                ext.length in 2..3 -> ext.toIntOrNull()
                else -> null
            } ?: continue
            slots.add(
                GameSaveSlot(
                    slot = slot,
                    name = "Slot $slot",
                    modifiedAtMs = f.lastModified(),
                    file = f
                )
            )
        }
        return slots.sortedWith(compareByDescending<GameSaveSlot> { it.modifiedAtMs }.thenByDescending { it.slot })
    }

    fun setGameOriginalGui(target: String, key: String, useOriginal: Boolean) {
        val file = activeIniFile()
        if (!file.exists() || !file.canRead()) return
        val sections = parseIni(file.readText())
        val kv = sections[target] ?: return
        kv[key] = if (useOriginal) "true" else "false"
        writeIni(file, sections)
    }

    companion object {
        fun parseIni(text: String): LinkedHashMap<String, LinkedHashMap<String, String>> {
            val map = linkedMapOf<String, LinkedHashMap<String, String>>()
            var current = ""
            for (raw in text.lineSequence()) {
                val line = raw.trim()
                if (line.isEmpty() || line.startsWith("#") || line.startsWith(";")) continue
                if (line.startsWith("[") && line.endsWith("]")) {
                    current = line.substring(1, line.length - 1).trim()
                    map.getOrPut(current) { linkedMapOf() }
                } else if (current.isNotEmpty()) {
                    val eq = line.indexOf('=')
                    if (eq > 0) {
                        val k = line.substring(0, eq).trim()
                        val v = line.substring(eq + 1).trim()
                        if (k.isNotEmpty()) map[current]?.set(k, v)
                    }
                }
            }
            return map
        }

        private val iniLock = Any()

        /** Écriture atomique (fichier temporaire puis renommage), une à la fois : jamais d'ini tronqué. */
        fun writeIni(file: File, sections: Map<String, Map<String, String>>) {
            synchronized(iniLock) {
                val tmp = File(file.parentFile, file.name + ".tmp")
                tmp.writeText(serializeIni(sections))
                if (!tmp.renameTo(file)) {
                    file.writeText(serializeIni(sections))
                    tmp.delete()
                }
            }
        }

        private fun clean(t: String) = t.replace('\n', ' ').replace('\r', ' ')

        fun serializeIni(sections: Map<String, Map<String, String>>): String {
            val sb = StringBuilder()
            for ((sec, kv) in sections) {
                sb.append('[').append(clean(sec)).append("]\n")
                for ((k, v) in kv) {
                    if (v.isNotEmpty()) sb.append(clean(k)).append('=').append(clean(v)).append('\n')
                }
                sb.append('\n')
            }
            return sb.toString()
        }
    }
}
