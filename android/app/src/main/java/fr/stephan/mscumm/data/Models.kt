package fr.stephan.mscumm.data

import java.io.File

object HuionPaths {
    const val GAMES_DIR_PATH = "/storage/emulated/0/Games/Scummvm"
    const val SAVES_DIR_PATH = "/storage/emulated/0/Games/Scummvm/_saves"
    const val INI_FILE_PATH = "/storage/emulated/0/Games/Scummvm/mscumm.ini"

    val gamesDir: File get() = File(GAMES_DIR_PATH)
    val savesDir: File get() = File(SAVES_DIR_PATH)
    val iniFile: File get() = File(INI_FILE_PATH)
}

enum class EngineCategory(val label: String) {
    SCUMM("SCUMM"),
    SCI("SCI"),
    REVOLUTION("Revolution"),
    GRIM("Grim"),
    MOHAWK("Mohawk"),
    OTHER("Autres");

    companion object {
        fun fromEngineId(engineId: String): EngineCategory {
            val id = engineId.lowercase()
            return when {
                id == "scumm" || id.startsWith("scumm:") -> SCUMM
                id == "sci" || id == "agi" || id.startsWith("sci:") -> SCI
                id in setOf("sword1", "sword2", "sword25", "sky", "lure") -> REVOLUTION
                id in setOf("grim", "myst3", "stark", "twine") -> GRIM
                id == "mohawk" -> MOHAWK
                else -> OTHER
            }
        }
    }
}

enum class StylusSideAction(val key: String) {
    RIGHT_CLICK("right_click"),
    MENU_F5("menu_f5"),
    PAUSE("pause");

    companion object {
        fun fromKey(k: String?): StylusSideAction = entries.firstOrNull { it.key == k } ?: RIGHT_CLICK
    }
}

enum class HudMode(val key: String) {
    VISIBLE("visible"),
    COLLAPSED("collapsed"),
    HIDDEN("hidden");

    companion object {
        fun fromKey(k: String?): HudMode = entries.firstOrNull { it.key == k } ?: VISIBLE
    }
}

enum class ThemeMode(val key: String) {
    DARK("dark"),
    LIGHT("light"),
    AUTO("auto");

    companion object {
        fun fromKey(k: String?): ThemeMode = entries.firstOrNull { it.key == k } ?: DARK
    }
}

enum class RenderMode(val key: String, val nativeId: Int) {
    CLASSIC("classic", 0),
    GOUACHE("gouache", 1),
    HD2D("hd2d", 2),
    GOUACHE_HD2D("gouache_hd2d", 3);

    fun next(): RenderMode = entries[(ordinal + 1) % entries.size]

    companion object {
        fun fromKey(k: String?): RenderMode = entries.firstOrNull { it.key == k } ?: CLASSIC
    }
}

private val SAVE_LOAD_MENU_ENGINES = setOf(
    "sci", "agi", "sherlock", "groovie", "dreamweb", "neverhood",
    "drascula", "nancy", "trecision", "toltecs", "cine", "ultima",
    "zvision", "tot", "waynesworld"
)

data class GameSaveSlot(
    val slot: Int,
    val name: String,
    val modifiedAtMs: Long,
    val file: File
)

data class ScummGame(
    val target: String,
    val engineId: String,
    val gameId: String,
    val title: String,
    val path: String,
    val language: String = "FR",
    val platform: String = "DOS",
    val extra: String = "",
    val isFavorite: Boolean = false,
    val lastPlayedMs: Long = 0L,
    val autoConfigured: Boolean = false,
    val musicDriver: String = "auto",
    val aspectRatio43: Boolean = true,
    val originalGui: Boolean? = null,
    val cdPaths: List<String> = emptyList(),
    val saves: List<GameSaveSlot> = emptyList(),
    val views: List<GameSaveSlot> = emptyList()
) {
    val category: EngineCategory get() = EngineCategory.fromEngineId(engineId)

    val gameMenuConfigKey: String?
        get() {
            val lower = engineId.lowercase()
            if (lower == "scumm") return "original_gui"
            return if (lower in SAVE_LOAD_MENU_ENGINES) "originalsaveload" else null
        }

    val monogram: String
        get() {
            val stop = setOf("the", "of", "and", "le", "la", "les", "de", "du", "des", "a", "an")
            val words = title.split(Regex("[^A-Za-z0-9]+")).filter { it.isNotEmpty() }
            val sig = words.filter { it.lowercase() !in stop }
            val pick = if (sig.size >= 2) sig else words
            return if (pick.size >= 2) {
                "${pick[0][0]}${pick[1][0]}".uppercase()
            } else {
                title.take(2).uppercase()
            }
        }

    val shortPath: String
        get() = path.removePrefix("/storage/emulated/0")
}

data class HuionPrefs(
    val stylusHover: Boolean = true,
    val stylusSideAction: StylusSideAction = StylusSideAction.RIGHT_CLICK,
    val palmRejection: Boolean = true,
    val touchFallback: Boolean = true,
    val hudMode: HudMode = HudMode.VISIBLE,
    val themeMode: ThemeMode = ThemeMode.DARK,
    val renderMode: RenderMode = RenderMode.CLASSIC,
    val scaler: String = "normal",
    val scaleFactor: Int = 1,
    val shader: String = "",
    val gamesDirPath: String = HuionPaths.GAMES_DIR_PATH,
    val sharpPixels: Boolean = true,
    val aspectRatio43: Boolean = true,
    val autoDetectOnLaunch: Boolean = true,
    val autoConfigureOnDetect: Boolean = true,
    val modernGameMenus: Boolean = true,
    val liveTranslation: Boolean = java.util.Locale.getDefault().language == "fr"
)
