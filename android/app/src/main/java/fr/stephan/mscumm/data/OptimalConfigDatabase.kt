package fr.stephan.mscumm.data

import android.content.Context
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

data class OptimalProfile(
    val label: String,
    val gfxMode: String,
    val stretchMode: String,
    val filtering: Boolean,
    val shader: String,
    val aspectRatio: Boolean,
    val musicDriver: String,
    val subtitles: Boolean,
    val speechMute: Boolean,
    val talkspeed: Int?,
    val enableGS: Boolean?
)

enum class OptimalMatchKind { EXACT, ENGINE, FALLBACK }

data class OptimalMatch(
    val kind: OptimalMatchKind,
    val profile: OptimalProfile,
    val databaseVersion: Int
)

sealed class DbUpdateResult {
    data class Updated(val version: Int, val gamesCount: Int) : DbUpdateResult()
    data class UpToDate(val version: Int) : DbUpdateResult()
    data class Failed(val message: String) : DbUpdateResult()
}

class OptimalConfigDatabase(private val context: Context) {
    var version: Int = 1
        private set
    var updatedAt: String = "2026-12-14"
        private set
    var sourceUrl: String = "https://raw.githubusercontent.com/starbudweiser/mSCUMM/main/database/optimal-configs.json"
        private set

    private var engineDefaults: Map<String, OptimalProfile> = emptyMap()
    private var games: Map<String, OptimalProfile> = emptyMap()

    val gamesCount: Int get() = games.size
    val enginesCount: Int get() = engineDefaults.size

    private val universalFallback = OptimalProfile(
        label = "Standard ScummVM · 4:3",
        gfxMode = "opengl",
        stretchMode = "pixel-perfect",
        filtering = false,
        shader = "",
        aspectRatio = true,
        musicDriver = "auto",
        subtitles = true,
        speechMute = false,
        talkspeed = null,
        enableGS = null
    )

    init {
        loadBestAvailable()
    }

    private fun cacheFile(): File {
        val ext = File(HuionPaths.gamesDir, "optimal-configs.json")
        return if (HuionPaths.gamesDir.exists() && HuionPaths.gamesDir.canWrite()) {
            ext
        } else {
            File(context.filesDir, "optimal-configs.json")
        }
    }

    fun loadBestAvailable() {
        val bundledJson = runCatching {
            context.assets.open("optimal-configs.json").bufferedReader().use { it.readText() }
        }.getOrNull()

        val cachedJson = runCatching {
            val f = cacheFile()
            if (f.exists()) f.readText() else null
        }.getOrNull()

        val bundled = bundledJson?.let { parsePayload(it) }
        val cached = cachedJson?.let { parsePayload(it) }

        val chosen = when {
            cached != null && bundled != null -> if (cached.version >= bundled.version) cached else bundled
            cached != null -> cached
            bundled != null -> bundled
            else -> null
        }

        if (chosen != null) {
            version = chosen.version
            updatedAt = chosen.updatedAt
            sourceUrl = chosen.sourceUrl
            engineDefaults = chosen.engineDefaults
            games = chosen.games
        }
    }

    fun resolve(engineId: String, gameId: String): OptimalMatch {
        val gKey = gameId.lowercase()
        val eKey = engineId.lowercase()
        games[gKey]?.let { return OptimalMatch(OptimalMatchKind.EXACT, it, version) }
        val baseKey = gKey.substringBefore('-')
        games[baseKey]?.let { return OptimalMatch(OptimalMatchKind.EXACT, it, version) }
        engineDefaults[eKey]?.let { return OptimalMatch(OptimalMatchKind.ENGINE, it, version) }
        return OptimalMatch(OptimalMatchKind.FALLBACK, universalFallback, version)
    }

    fun applyToIniSection(section: MutableMap<String, String>, match: OptimalMatch) {
        val p = match.profile
        section["stretch_mode"] = p.stretchMode
        section["filtering"] = if (p.filtering) "true" else "false"
        section["aspect_ratio"] = if (p.aspectRatio) "true" else "false"
        section["music_driver"] = p.musicDriver
        section["subtitles"] = if (p.subtitles) "true" else "false"
        section["speech_mute"] = if (p.speechMute) "true" else "false"
        if (p.talkspeed != null) section["talkspeed"] = p.talkspeed.toString()
        if (p.enableGS != null) section["enable_gs"] = if (p.enableGS) "true" else "false"
        section["mscumm_autoconfig"] = "true"
        section["mscumm_profile_ver"] = match.databaseVersion.toString()
    }

    /** Interroge la base distante et met à jour le cache local si une version plus récente existe. */
    fun updateFromRemoteSync(): DbUpdateResult {
        return try {
            val conn = (URL(sourceUrl).openConnection() as HttpURLConnection).apply {
                connectTimeout = 10_000
                readTimeout = 15_000
                useCaches = false
                requestMethod = "GET"
            }
            val code = conn.responseCode
            if (code != 200) {
                conn.disconnect()
                return DbUpdateResult.Failed("HTTP $code")
            }
            val body = conn.inputStream.bufferedReader().use { it.readText() }.take(2_000_000)
            conn.disconnect()
            val parsed = parsePayload(body) ?: return DbUpdateResult.Failed("Format JSON invalide")
            if (parsed.version > version || parsed.games.size > games.size) {
                cacheFile().apply {
                    parentFile?.mkdirs()
                    writeText(body)
                }
                version = parsed.version
                updatedAt = parsed.updatedAt
                sourceUrl = parsed.sourceUrl
                engineDefaults = parsed.engineDefaults
                games = parsed.games
                DbUpdateResult.Updated(version, games.size)
            } else {
                DbUpdateResult.UpToDate(version)
            }
        } catch (e: Exception) {
            DbUpdateResult.Failed(e.message ?: "Erreur réseau")
        }
    }

    private data class ParsedPayload(
        val version: Int,
        val updatedAt: String,
        val sourceUrl: String,
        val engineDefaults: Map<String, OptimalProfile>,
        val games: Map<String, OptimalProfile>
    )

    private fun parsePayload(raw: String): ParsedPayload? = runCatching {
        val root = JSONObject(raw)
        val ver = root.optInt("version", 1)
        val upd = root.optString("updatedAt", "2026-12-14")
        val src = root.optString("sourceUrl", sourceUrl).takeIf { it.startsWith("https://raw.githubusercontent.com/starbudweiser/") } ?: sourceUrl
        val engObj = root.optJSONObject("engineDefaults") ?: JSONObject()
        val gamesObj = root.optJSONObject("games") ?: JSONObject()

        fun parseMap(obj: JSONObject): Map<String, OptimalProfile> {
            val out = linkedMapOf<String, OptimalProfile>()
            val it = obj.keys()
            while (it.hasNext()) {
                val k = it.next()
                val p = obj.optJSONObject(k) ?: continue
                out[k.lowercase()] = OptimalProfile(
                    label = p.optString("label", k),
                    gfxMode = p.optString("gfxMode", "opengl"),
                    stretchMode = p.optString("stretchMode", "pixel-perfect"),
                    filtering = p.optBoolean("filtering", false),
                    shader = p.optString("shader", ""),
                    aspectRatio = p.optBoolean("aspectRatio", true),
                    musicDriver = p.optString("musicDriver", "auto"),
                    subtitles = p.optBoolean("subtitles", true),
                    speechMute = p.optBoolean("speechMute", false),
                    talkspeed = if (p.has("talkspeed") && !p.isNull("talkspeed")) p.optInt("talkspeed") else null,
                    enableGS = if (p.has("enableGS") && !p.isNull("enableGS")) p.optBoolean("enableGS") else null
                )
            }
            return out
        }

        val engs = parseMap(engObj)
        if (engs.isEmpty()) return null
        ParsedPayload(ver, upd, src, engs, parseMap(gamesObj))
    }.getOrNull()
}
