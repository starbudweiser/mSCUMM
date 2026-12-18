package fr.stephan.mscumm

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.Settings
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.ui.draw.blur
import androidx.compose.ui.unit.dp
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.foundation.layout.fillMaxSize
import fr.stephan.mscumm.ui.SplashOverlay
import java.io.File
import fr.stephan.mscumm.data.*
import fr.stephan.mscumm.engine.HuionGameActivity
import fr.stephan.mscumm.ui.LibraryScreen
import fr.stephan.mscumm.ui.MScummTheme
import fr.stephan.mscumm.ui.SettingsScreen
import fr.stephan.mscumm.ui.UpdatePrompt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.scummvm.scummvm.R

class MainActivity : ComponentActivity() {
    private lateinit var store: ScummIniStore
    private lateinit var optimalDb: OptimalConfigDatabase
    private var refreshNonce by mutableIntStateOf(0)
    private var didAutoDetectThisSession = false
    private var showSettingsState by mutableStateOf(false)

    private val scanLauncher = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        val prefs = store.loadPrefs()
        if (hasFullStorageAccess() && prefs.autoConfigureOnDetect) {
            store.applyOptimalConfigToAll(optimalDb, onlyUnconfigured = true)
        }
        refreshNonce++
        showSettingsState = false
        val count = store.loadGames().size
        Toast.makeText(this, getString(R.string.mscumm_scan_done, count), Toast.LENGTH_SHORT).show()
    }

    private val folderPicker = registerForActivityResult(ActivityResultContracts.OpenDocumentTree()) { uri ->
        if (uri != null) {
            val resolved = resolveTreeUriToPath(uri)
            val root = File("/storage/emulated/0").canonicalFile
            if (resolved != null && File(resolved).canonicalFile != root) {
                val updated = store.loadPrefs().copy(gamesDirPath = resolved)
                store.savePrefs(updated)
                refreshNonce++
                launchScanAllGames(File(resolved))
            } else {
                Toast.makeText(this, getString(R.string.mscumm_folder_unreadable), Toast.LENGTH_SHORT).show()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        store = ScummIniStore(this)
        optimalDb = OptimalConfigDatabase(this)

        setContent {
            val scope = rememberCoroutineScope()
            val nonce = refreshNonce
            var prefs by remember { mutableStateOf(store.loadPrefs()) }
            var games by remember { mutableStateOf<List<ScummGame>>(emptyList()) }
            var hasAccess by remember(nonce) { mutableStateOf(hasFullStorageAccess()) }
            var showSettings by remember { ::showSettingsState }
            var dbUpdating by remember { mutableStateOf(false) }
            var dbStatusText by remember { mutableStateOf<String?>(null) }

            LaunchedEffect(nonce) {
                val (loadedPrefs, loadedGames) = withContext(Dispatchers.IO) {
                    store.loadPrefs() to store.loadGames()
                }
                prefs = loadedPrefs
                games = loadedGames
                hasAccess = hasFullStorageAccess()
            }

            // Auto-détection au lancement si /Games/Scummvm contient de nouveaux dossiers non scannés
            LaunchedEffect(hasAccess, prefs.autoDetectOnLaunch) {
                if (hasAccess && prefs.autoDetectOnLaunch && !didAutoDetectThisSession) {
                    didAutoDetectThisSession = true
                    val hasNew = withContext(Dispatchers.IO) { store.hasNewGameFolders() }
                    if (hasNew) {
                        launchScanAllGames()
                    }
                }
            }

            LaunchedEffect(Unit) { Updater.autoCheck(this@MainActivity) }

            var showSplash by rememberSaveable { mutableStateOf(true) }
            MScummTheme(mode = prefs.themeMode) {
              androidx.compose.foundation.layout.Box(androidx.compose.ui.Modifier.fillMaxSize()) {
              // Le contenu est flouté et assombri pendant le logo animé d'ouverture ; le logo, lui, reste net.
              androidx.compose.foundation.layout.Box(
                  androidx.compose.ui.Modifier.fillMaxSize()
                      .blur(if (showSplash) 3.dp else 0.dp)
              ) {
                UpdatePrompt()
                if (showSettings) {
                    SettingsScreen(
                        prefs = prefs,
                        optimalDb = optimalDb,
                        dbStatusText = dbStatusText,
                        dbUpdating = dbUpdating,
                        hasStorageAccess = hasAccess,
                        onUpdatePrefs = { updated ->
                            prefs = updated
                            store.savePrefs(updated)
                        },
                        onUpdateDatabase = {
                            if (!dbUpdating) {
                                dbUpdating = true
                                dbStatusText = getString(R.string.mscumm_db_updating)
                                scope.launch {
                                    val res = withContext(Dispatchers.IO) { optimalDb.updateFromRemoteSync() }
                                    dbUpdating = false
                                    dbStatusText = when (res) {
                                        is DbUpdateResult.Updated -> {
                                            store.applyOptimalConfigToAll(optimalDb, onlyUnconfigured = false)
                                            refreshNonce++
                                            getString(R.string.mscumm_db_updated, res.version, res.gamesCount)
                                        }
                                        is DbUpdateResult.UpToDate -> getString(R.string.mscumm_db_uptodate, res.version)
                                        is DbUpdateResult.Failed -> res.message
                                    }
                                }
                            }
                        },
                        onOptimizeAllGames = {
                            val n = store.applyOptimalConfigToAll(optimalDb, onlyUnconfigured = false)
                            refreshNonce++
                            Toast.makeText(this@MainActivity, "$n jeux optimisés (v${optimalDb.version})", Toast.LENGTH_SHORT).show()
                        },
                        onPickGamesFolder = { folderPicker.launch(null) },
                        onRequestStorage = { requestFullStorageAccess() },
                        onBack = { showSettings = false }
                    )
                } else {
                    LibraryScreen(
                        games = games,
                        prefs = prefs,
                        optimalDb = optimalDb,
                        hasStorageAccess = hasAccess,
                        onRequestStorage = { requestFullStorageAccess() },
                        onScanGames = { launchScanAllGames() },
                        onOpenSettings = { showSettings = true },
                        onToggleFavorite = { game ->
                            store.toggleFavorite(game.target)
                            games = store.loadGames()
                        },
                        onToggleGameMenus = { game ->
                            val key = game.gameMenuConfigKey
                            if (key != null) {
                                val currentlyOriginal = game.originalGui ?: !prefs.modernGameMenus
                                store.setGameOriginalGui(game.target, key, !currentlyOriginal)
                                refreshNonce++
                            }
                        },
                        onAutoConfigGame = { game ->
                            val match = store.applyOptimalConfig(game.target, optimalDb)
                            refreshNonce++
                            if (match != null) {
                                Toast.makeText(this@MainActivity, match.profile.label, Toast.LENGTH_SHORT).show()
                            }
                        },
                        onUpdateCdPaths = { game, newPaths ->
                            store.updateCdPaths(game.target, newPaths)
                            refreshNonce++
                        },
                        onDiscoverCdPaths = { game ->
                            val found = store.discoverMultiCdPaths(game.path)
                            val merged = (game.cdPaths + found).distinct()
                            store.updateCdPaths(game.target, merged)
                            refreshNonce++
                        },
                        onLaunchGame = { game, slot ->
                            store.markPlayed(game.target)
                            launchGame(game, slot)
                        }
                    )
                }
                if (showSplash) {
                    androidx.compose.foundation.layout.Box(
                        androidx.compose.ui.Modifier.fillMaxSize()
                            .background(androidx.compose.ui.graphics.Color(0x33131316))
                    )
                }
              }
                if (showSplash) SplashOverlay { showSplash = false }
              }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        // Auto-configuration automatique de tout jeu fraîchement détecté par ScummVM
        // Lecture et écriture de l'ini hors du fil de l'interface (évite un ANR au retour du jeu).
        Thread {
            try {
                val prefs = store.loadPrefs()
                if (hasFullStorageAccess() && prefs.autoConfigureOnDetect) {
                    store.applyOptimalConfigToAll(optimalDb, onlyUnconfigured = true)
                }
            } catch (_: Exception) {}
            runOnUiThread { refreshNonce++ }
        }.start()
    }

    private fun hasFullStorageAccess(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            true
        }
    }

    private fun requestFullStorageAccess() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                val intent = Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION).apply {
                    data = Uri.parse("package:$packageName")
                }
                startActivity(intent)
            } catch (_: Exception) {
                startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
            }
        }
    }

    /** Convertit un URI OpenDocumentTree (primary:Games/Scummvm) en chemin réel /storage/emulated/0/... */
    private fun resolveTreeUriToPath(uri: Uri): String? {
        val docId = android.provider.DocumentsContract.getTreeDocumentId(uri) ?: return null
        val parts = docId.split(":")
        if (parts.size == 2 && parts[0].equals("primary", ignoreCase = true)) {
            return "/storage/emulated/0/${parts[1].trimStart('/')}"
        }
        return null
    }

    /** Déclenche la détection native ScummVM 2026.4.0 (--add --recursive) sur le dossier actif. */
    private fun launchScanAllGames(folder: File = store.activeGamesDir()) {
        folder.mkdirs()
        val ini = store.activeIniFile()
        store.syncGlobalsToIni(store.loadPrefs())
        val args = arrayOf(
            "ScummVM",
            "--config=${ini.absolutePath}",
            "--savepath=${store.activeSavesDir().absolutePath}",
            "--path=${folder.absolutePath}",
            "--add",
            "--recursive"
        )
        scanLauncher.launch(
            Intent(this, HuionGameActivity::class.java).apply {
                putExtra("mscumm_args", args)
                putExtra("mscumm_scan_only", true)
            }
        )
    }

    private fun launchGame(game: ScummGame, saveSlot: Int?) {
        val ini = store.activeIniFile()
        store.syncGlobalsToIni(store.loadPrefs())
        val args = mutableListOf(
            "ScummVM",
            "--config=${ini.absolutePath}",
            "--savepath=${store.activeSavesDir().absolutePath}"
        )
        if (saveSlot != null) {
            args.add("--save-slot=$saveSlot")
        }
        args.add(game.target)
        startActivity(
            Intent(this, HuionGameActivity::class.java).apply {
                putExtra("mscumm_args", args.toTypedArray())
                putExtra("mscumm_engine", game.engineId)
            }
        )
    }
}
