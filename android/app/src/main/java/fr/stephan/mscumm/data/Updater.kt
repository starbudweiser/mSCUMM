package fr.stephan.mscumm.data

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread
import org.json.JSONObject

sealed interface UpdateState {
    data object Idle : UpdateState
    data object Checking : UpdateState
    data object UpToDate : UpdateState
    data class Available(val version: String, val url: String) : UpdateState
    data object Downloading : UpdateState
    data object Failed : UpdateState
}

/**
 * Mise à jour depuis les releases GitHub. Android refuse lui-même un APK
 * dont l'identifiant ou la signature diffère de l'application installée.
 */
object Updater {
    private const val LATEST = "https://api.github.com/repos/starbudweiser/mSCUMM/releases/latest"
    private const val DOWNLOADS = "https://github.com/starbudweiser/mSCUMM/releases/download/"
    private const val INTERVAL = 24 * 3600 * 1000L

    var state by mutableStateOf<UpdateState>(UpdateState.Idle)
        private set

    private fun prefs(ctx: Context) = ctx.getSharedPreferences("updater", Context.MODE_PRIVATE)

    fun isAuto(ctx: Context) = prefs(ctx).getBoolean("auto", true)
    fun setAuto(ctx: Context, value: Boolean) = prefs(ctx).edit().putBoolean("auto", value).apply()

    fun currentVersion(ctx: Context): String =
        ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "0"

    fun isNewer(candidate: String, current: String): Boolean {
        fun parts(v: String) = v.trim().removePrefix("v").split(".")
            .map { p -> p.takeWhile { it.isDigit() }.toIntOrNull() ?: 0 }
        val a = parts(candidate)
        val b = parts(current)
        for (i in 0 until maxOf(a.size, b.size)) {
            val diff = a.getOrElse(i) { 0 } - b.getOrElse(i) { 0 }
            if (diff != 0) return diff > 0
        }
        return false
    }

    /** Vérification silencieuse au lancement, au plus une fois par jour. */
    fun autoCheck(ctx: Context) {
        if (ctx.packageName.endsWith(".dev") || !isAuto(ctx)) return
        if (System.currentTimeMillis() - prefs(ctx).getLong("lastCheck", 0) < INTERVAL) return
        check(ctx)
    }

    fun check(ctx: Context) {
        if (state == UpdateState.Checking || state == UpdateState.Downloading) return
        state = UpdateState.Checking
        val app = ctx.applicationContext
        val current = currentVersion(app)
        thread {
            state = try {
                val json = JSONObject(open(LATEST).inputStream.bufferedReader().use { it.readText() })
                val tag = json.getString("tag_name")
                prefs(app).edit().putLong("lastCheck", System.currentTimeMillis()).apply()
                if (!isNewer(tag, current)) {
                    UpdateState.UpToDate
                } else {
                    val assets = json.getJSONArray("assets")
                    val url = (0 until assets.length())
                        .map { assets.getJSONObject(it).getString("browser_download_url") }
                        .first { it.endsWith(".apk") && it.startsWith(DOWNLOADS) }
                    UpdateState.Available(tag.removePrefix("v"), url)
                }
            } catch (_: Exception) {
                UpdateState.Failed
            }
        }
    }

    fun install(ctx: Context) {
        val available = state as? UpdateState.Available ?: return
        if (!ctx.packageManager.canRequestPackageInstalls()) {
            ctx.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${ctx.packageName}"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            return
        }
        state = UpdateState.Downloading
        val app = ctx.applicationContext
        thread {
            try {
                val installer = app.packageManager.packageInstaller
                val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
                params.setAppPackageName(app.packageName)
                val id = installer.createSession(params)
                installer.openSession(id).use { session ->
                    try {
                        session.openWrite("update.apk", 0, -1).use { out ->
                            open(available.url).inputStream.use { it.copyTo(out, 1 shl 16) }
                            session.fsync(out)
                        }
                    } catch (e: Exception) {
                        session.abandon()
                        throw e
                    }
                    val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
                    val callback = PendingIntent.getBroadcast(app, id, Intent(app, UpdateReceiver::class.java), flags)
                    session.commit(callback.intentSender)
                }
            } catch (_: Exception) {
                state = UpdateState.Failed
            }
        }
    }

    internal fun onInstallStatus(status: Int) {
        state = if (status == PackageInstaller.STATUS_FAILURE_ABORTED) UpdateState.Idle else UpdateState.Failed
    }

    private fun open(url: String): HttpURLConnection {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.connectTimeout = 20_000
        connection.readTimeout = 60_000
        connection.setRequestProperty("User-Agent", "mSCUMM")
        if (connection.responseCode != 200) {
            connection.disconnect()
            error("HTTP ${connection.responseCode}")
        }
        return connection
    }
}

/** Reçoit la réponse de l'installeur : affiche la confirmation système. */
class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            @Suppress("DEPRECATION")
            val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return
            context.startActivity(confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            Updater.onInstallStatus(PackageInstaller.STATUS_FAILURE_ABORTED)
        } else if (status != PackageInstaller.STATUS_SUCCESS) {
            Updater.onInstallStatus(status)
        }
    }
}
