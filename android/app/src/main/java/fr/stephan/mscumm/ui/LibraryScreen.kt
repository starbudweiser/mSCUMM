package fr.stephan.mscumm.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.ui.window.DialogProperties
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Menu
import androidx.compose.ui.platform.LocalContext
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import fr.stephan.mscumm.data.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.scummvm.scummvm.R
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private enum class SideTab { ALL, FAV, RECENT }

@Composable
fun LibraryScreen(
    games: List<ScummGame>,
    prefs: HuionPrefs,
    optimalDb: OptimalConfigDatabase,
    hasStorageAccess: Boolean,
    onRequestStorage: () -> Unit,
    onScanGames: () -> Unit,
    onOpenEngineMenu: () -> Unit,
    onOpenSettings: () -> Unit,
    onToggleFavorite: (ScummGame) -> Unit,
    onToggleGameMenus: (ScummGame) -> Unit = {},
    onAutoConfigGame: (ScummGame) -> Unit,
    onUpdateCdPaths: (ScummGame, List<String>) -> Unit,
    onDiscoverCdPaths: (ScummGame) -> Unit,
    onLaunchGame: (ScummGame, Int?) -> Unit
) {
    val c = LocalFrdColors.current
    var sideTab by remember { mutableStateOf(SideTab.ALL) }
    var engineFilter by remember { mutableStateOf<EngineCategory?>(null) }
    var gridMode by remember { mutableStateOf(false) }
    var query by remember { mutableStateOf("") }
    var selectedTarget by rememberSaveable { mutableStateOf<String?>(null) }
    var detailOpen by rememberSaveable { mutableStateOf(false) }   // fiche du jeu en fenêtre (écrans moyens et étroits)
    var menuOpen by rememberSaveable { mutableStateOf(false) }     // barre latérale en fenêtre (écrans étroits)
    var cdPickerMode by remember { mutableStateOf<Boolean?>(null) } // null = closed, true = pick image, false = pick folder

    val filtered = remember(games, sideTab, engineFilter, query) {
        val q = query.trim().lowercase()
        games.filter { g ->
            if (sideTab == SideTab.FAV && !g.isFavorite) return@filter false
            if (sideTab == SideTab.RECENT && g.lastPlayedMs == 0L) return@filter false
            if (engineFilter != null && g.category != engineFilter) return@filter false
            if (q.isNotEmpty() && !("${g.title} ${g.engineId} ${g.gameId}".lowercase().contains(q))) return@filter false
            true
        }
    }

    val selectedGame = filtered.firstOrNull { it.target == selectedTarget } ?: filtered.firstOrNull()

    // Trois mises en page : large (3 colonnes, tablette 16:10), moyenne (2 colonnes, fiche en fenêtre),
    // étroite (liste seule, barre latérale et fiche en fenêtre : téléphone, pliable replié).
    BoxWithConstraints(
        modifier = Modifier
            .fillMaxSize()
            .background(c.bg)
            .systemBarsPadding()
            .padding(8.dp)
    ) {
        val layoutWide = maxWidth >= 780.dp      // une tablette 8 pouces fait environ 800 dp en paysage
        val layoutCompact = maxWidth < 520.dp
        val sidebarScrolls = !layoutWide || maxHeight < 480.dp   // écran large mais bas (téléphone en paysage)

        // ========== 1. BARRE LATÉRALE ==========
        val sidebarPanel: @Composable (Modifier) -> Unit = { panelMod ->
        Column(
            modifier = panelMod
                .fillMaxHeight()
                .clip(RoundedCornerShape(FrdDimens.radiusPanel))
                .background(c.raised)
                .border(0.5.dp, c.border, RoundedCornerShape(FrdDimens.radiusPanel))
                .padding(horizontal = 10.dp, vertical = 8.dp)
                .then(if (!sidebarScrolls) Modifier else Modifier.verticalScroll(rememberScrollState())),
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            // Logo officiel complet ScummVM
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 1.dp),
                contentAlignment = Alignment.Center
            ) {
                Image(
                    painter = painterResource(R.drawable.mscumm_logo),
                    contentDescription = "mSCUMM",
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.height(54.dp)
                )
            }
            HorizontalDivider(thickness = 0.5.dp, color = c.border)

            // Vues Bibliothèque
            Column(verticalArrangement = Arrangement.spacedBy(1.dp)) {
                SectionHeader(stringResource(R.string.mscumm_library))
                SideNavRow(stringResource(R.string.mscumm_all_games), games.size, sideTab == SideTab.ALL) {
                    sideTab = SideTab.ALL
                }
                SideNavRow(stringResource(R.string.mscumm_favorites), games.count { it.isFavorite }, sideTab == SideTab.FAV) {
                    sideTab = SideTab.FAV
                }
                SideNavRow(stringResource(R.string.mscumm_recent), games.count { it.lastPlayedMs > 0L }, sideTab == SideTab.RECENT) {
                    sideTab = SideTab.RECENT
                }
            }

            // Grille symétrique 2×3 moteurs (zéro ligne orpheline, aplat plein sans contour)
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                SectionHeader(stringResource(R.string.mscumm_engines))
                val pills: List<Pair<String, EngineCategory?>> = listOf(
                    stringResource(R.string.mscumm_engine_all) to null,
                    "SCUMM" to EngineCategory.SCUMM,
                    "SCI" to EngineCategory.SCI,
                    "Revolution" to EngineCategory.REVOLUTION,
                    "Grim" to EngineCategory.GRIM,
                    "Autres" to EngineCategory.OTHER
                )
                for (rowIdx in 0 until 3) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(5.dp)
                    ) {
                        for (colIdx in 0 until 2) {
                            val (label, cat) = pills[rowIdx * 2 + colIdx]
                            val on = engineFilter == cat
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .height(24.dp)
                                    .clip(CircleShape)
                                    .background(if (on) c.accent else c.control)
                                    .clickable { engineFilter = if (on) null else cat },
                                contentAlignment = Alignment.Center
                            ) {
                                Text(
                                    text = label,
                                    fontSize = 11.sp,
                                    fontWeight = if (on) FontWeight.SemiBold else FontWeight.Medium,
                                    color = if (on) c.onAccent else c.text,
                                    maxLines = 1
                                )
                            }
                        }
                    }
                }
            }

            if (!sidebarScrolls) Spacer(modifier = Modifier.weight(1f)) else Spacer(modifier = Modifier.height(8.dp))

            // Encart stockage /Games/Scummvm centré
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(FrdDimens.radiusControl))
                    .background(c.card)
                    .border(0.5.dp, c.border, RoundedCornerShape(FrdDimens.radiusControl))
                    .padding(horizontal = 8.dp, vertical = 7.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                Text(
                    text = prefs.gamesDirPath.removePrefix("/storage/emulated/0").ifEmpty { "/Games/Scummvm" },
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    color = c.accentText,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Box(
                    modifier = Modifier
                        .height(26.dp)
                        .clip(RoundedCornerShape(FrdDimens.radiusControl))
                        .background(if (hasStorageAccess) c.control else c.accent)
                        .clickable { if (hasStorageAccess) onScanGames() else onRequestStorage() }
                        .padding(horizontal = 12.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = if (hasStorageAccess) stringResource(R.string.mscumm_scan) else stringResource(R.string.mscumm_perm_needed),
                        fontSize = 11.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = if (hasStorageAccess) c.text else c.onAccent,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }

            // Pied barre latérale
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .height(32.dp)
                        .clip(RoundedCornerShape(FrdDimens.radiusControl))
                        .background(c.control)
                        .clickable { onOpenEngineMenu() },
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = stringResource(R.string.mscumm_add_game),
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium,
                        color = c.text,
                        maxLines = 1
                    )
                }
                Box(
                    modifier = Modifier
                        .size(32.dp)
                        .clip(RoundedCornerShape(FrdDimens.radiusControl))
                        .background(c.control)
                        .clickable { onOpenSettings() },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Tune,
                        contentDescription = stringResource(R.string.mscumm_settings),
                        tint = c.textMuted,
                        modifier = Modifier.size(16.dp)
                    )
                }
            }
        }
        }

        // ========== 2. ZONE CENTRALE : BIBLIOTHÈQUE ==========
        val centerPanel: @Composable (Modifier) -> Unit = { panelMod ->
        Column(
            modifier = panelMod
                .fillMaxHeight()
                .clip(RoundedCornerShape(FrdDimens.radiusPanel))
                .background(c.card)
                .border(0.5.dp, c.border, RoundedCornerShape(FrdDimens.radiusPanel))
                .padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (layoutCompact) {
                        Icon(
                            Icons.Rounded.Menu,
                            contentDescription = null,
                            tint = c.text,
                            modifier = Modifier.size(22.dp).clickable { menuOpen = true }
                        )
                    }
                    Text(stringResource(R.string.mscumm_library), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = c.text)
                    Text(stringResource(R.string.mscumm_games_count, filtered.size), fontSize = 12.sp, color = c.textMuted)
                }
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(c.control)
                        .padding(2.dp),
                    horizontalArrangement = Arrangement.spacedBy(2.dp)
                ) {
                    SegChip(stringResource(R.string.mscumm_view_list), !gridMode) { gridMode = false }
                    SegChip(stringResource(R.string.mscumm_view_grid), gridMode) { gridMode = true }
                }
            }

            // Barre de recherche en capsule
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(36.dp)
                    .clip(CircleShape)
                    .background(c.control)
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Icon(Icons.Rounded.Search, contentDescription = null, tint = c.textMuted, modifier = Modifier.size(16.dp))
                Box(modifier = Modifier.weight(1f)) {
                    if (query.isEmpty()) {
                        Text(stringResource(R.string.mscumm_search_hint), fontSize = 12.5.sp, color = c.textMuted)
                    }
                    BasicTextField(
                        value = query,
                        onValueChange = { query = it },
                        singleLine = true,
                        textStyle = TextStyle(fontSize = 12.5.sp, color = c.text),
                        cursorBrush = SolidColor(c.accent),
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }

            if (games.isEmpty()) {
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth(),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center
                ) {
                    Image(
                        painter = painterResource(R.drawable.mscumm_emblem),
                        contentDescription = null,
                        modifier = Modifier.size(54.dp)
                    )
                    Spacer(Modifier.height(12.dp))
                    Text(stringResource(R.string.mscumm_empty_title), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = c.text)
                    Spacer(Modifier.height(6.dp))
                    Text(
                        text = stringResource(R.string.mscumm_empty_body),
                        fontSize = 12.5.sp,
                        color = c.textMuted,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.widthIn(max = 320.dp)
                    )
                    Spacer(Modifier.height(14.dp))
                    Box(
                        modifier = Modifier
                            .height(38.dp)
                            .clip(RoundedCornerShape(FrdDimens.radiusControl))
                            .background(c.accent)
                            .clickable { if (hasStorageAccess) onScanGames() else onRequestStorage() }
                            .padding(horizontal = 18.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = if (hasStorageAccess) stringResource(R.string.mscumm_scan) else stringResource(R.string.mscumm_perm_needed),
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = c.onAccent
                        )
                    }
                }
            } else if (!gridMode) {
                LazyColumn(
                    modifier = Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    items(filtered, key = { it.target }) { game ->
                        GameListRow(
                            game = game,
                            selected = selectedGame?.target == game.target,
                            onClick = { selectedTarget = game.target; detailOpen = true }
                        )
                    }
                }
            } else {
                LazyVerticalGrid(
                    columns = GridCells.Adaptive(minSize = 150.dp),
                    modifier = Modifier.weight(1f),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    items(filtered, key = { it.target }) { game ->
                        GameGridTile(
                            game = game,
                            selected = selectedGame?.target == game.target,
                            onClick = { selectedTarget = game.target; detailOpen = true }
                        )
                    }
                }
            }

            HorizontalDivider(thickness = 0.5.dp, color = c.border)
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(stringResource(R.string.mscumm_games_count, filtered.size), fontSize = 11.sp, color = c.textMuted)
                val metrics = LocalContext.current.resources.displayMetrics
                Text(
                    stringResource(R.string.mscumm_arch_footer, "${maxOf(metrics.widthPixels, metrics.heightPixels)}×${minOf(metrics.widthPixels, metrics.heightPixels)}"),
                    fontSize = 11.sp, color = c.textMuted, maxLines = 1, overflow = TextOverflow.Ellipsis
                )
            }
        }
        }

        // ========== 3. PANNEAU DE DÉTAIL + STYLET ==========
        val detailPanel: @Composable (Modifier) -> Unit = { panelMod ->
        Column(
            modifier = panelMod
                .fillMaxHeight()
                .clip(RoundedCornerShape(FrdDimens.radiusPanel))
                .background(c.raised)
                .border(0.5.dp, c.border, RoundedCornerShape(FrdDimens.radiusPanel))
                .padding(12.dp)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(9.dp)
        ) {
            if (selectedGame != null) {
                val sw = selectedGame.category.pastel()
                val latest = selectedGame.saves.firstOrNull()

                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .size(46.dp)
                            .clip(RoundedCornerShape(FrdDimens.radiusControl))
                            .background(sw.fill),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(selectedGame.monogram, fontSize = 15.sp, fontWeight = FontWeight.ExtraBold, color = sw.ink)
                    }
                    Column(modifier = Modifier.weight(1f)) {
                        Text(selectedGame.title, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = c.text, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        Text("${selectedGame.platform} · ${selectedGame.language}", fontSize = 11.5.sp, color = c.textMuted)
                    }
                }

                // Bouton Lancer / Reprendre + Favori
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(
                        modifier = Modifier
                            .weight(1f)
                            .height(38.dp)
                            .clip(RoundedCornerShape(FrdDimens.radiusControl))
                            .background(c.accent)
                            .clickable { onLaunchGame(selectedGame, latest?.slot) },
                        horizontalArrangement = Arrangement.Center,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(Icons.Rounded.PlayArrow, contentDescription = null, tint = c.onAccent, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(4.dp))
                        Text(
                            text = if (latest != null) stringResource(R.string.mscumm_resume_slot, latest.slot) else stringResource(R.string.mscumm_launch),
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = c.onAccent,
                            maxLines = 1
                        )
                    }
                    Box(
                        modifier = Modifier
                            .size(38.dp)
                            .clip(RoundedCornerShape(FrdDimens.radiusControl))
                            .background(if (selectedGame.isFavorite) c.selected else c.control)
                            .clickable { onToggleFavorite(selectedGame) },
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            imageVector = if (selectedGame.isFavorite) Icons.Rounded.Star else Icons.Rounded.StarBorder,
                            contentDescription = null,
                            tint = if (selectedGame.isFavorite) c.accentText else c.textMuted,
                            modifier = Modifier.size(18.dp)
                        )
                    }
                }

                // Sauvegardes locales
                if (selectedGame.views.isNotEmpty()) {
                    DetailCard(title = stringResource(R.string.mscumm_recent_views)) {
                        selectedGame.views.chunked(3).forEach { line ->
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                                line.forEach { view ->
                                    val image = remember(view.file.path, view.modifiedAtMs) {
                                        android.graphics.BitmapFactory.decodeFile(view.file.path)?.asImageBitmap()
                                    }
                                    if (image != null) {
                                        androidx.compose.foundation.Image(
                                            bitmap = image,
                                            contentDescription = null,
                                            contentScale = ContentScale.FillWidth,
                                            modifier = Modifier.weight(1f).clip(RoundedCornerShape(6.dp))
                                                .clickable { onLaunchGame(selectedGame, view.slot) }
                                        )
                                    }
                                }
                                repeat(3 - line.size) { Spacer(Modifier.weight(1f)) }
                            }
                            Spacer(Modifier.height(8.dp))
                        }
                    }
                }
                DetailCard(title = stringResource(R.string.mscumm_local_saves)) {
                    if (selectedGame.saves.isEmpty()) {
                        Text(stringResource(R.string.mscumm_no_saves), fontSize = 11.5.sp, color = c.textMuted)
                    } else {
                        val fmt = remember { SimpleDateFormat("dd/MM", Locale.getDefault()) }
                        selectedGame.saves.take(2).forEach { save ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(6.dp))
                                    .background(c.control)
                                    .clickable { onLaunchGame(selectedGame, save.slot) }
                                    .padding(horizontal = 8.dp, vertical = 5.dp),
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text(save.name, fontSize = 11.5.sp, color = c.text, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text(fmt.format(Date(save.modifiedAtMs)), fontSize = 11.sp, color = c.textMuted)
                            }
                        }
                    }
                }

                // Configuration du jeu + Profil optimal auto
                val match = remember(selectedGame.target, optimalDb.version) {
                    optimalDb.resolve(selectedGame.engineId, selectedGame.gameId)
                }
                val badgeText = when (match.kind) {
                    OptimalMatchKind.EXACT -> stringResource(R.string.mscumm_profile_exact)
                    OptimalMatchKind.ENGINE -> stringResource(R.string.mscumm_profile_engine)
                    OptimalMatchKind.FALLBACK -> stringResource(R.string.mscumm_profile_fallback)
                }
                DetailCard(title = stringResource(R.string.mscumm_config)) {
                    val renderLabel = when (prefs.renderMode) {
                        RenderMode.CLASSIC -> if (selectedGame.aspectRatio43) "4:3" else "Natif"
                        RenderMode.GOUACHE -> "${stringResource(R.string.mscumm_render_gouache)}${if (selectedGame.aspectRatio43) " · 4:3" else ""}"
                        RenderMode.HD2D -> "${stringResource(R.string.mscumm_render_hd2d)}${if (selectedGame.aspectRatio43) " · 4:3" else ""}"
                        RenderMode.GOUACHE_HD2D -> "${stringResource(R.string.mscumm_render_gouache_hd2d)}${if (selectedGame.aspectRatio43) " · 4:3" else ""}"
                    }
                    KvLine(stringResource(R.string.mscumm_engine), selectedGame.engineId.uppercase())
                    KvLine(stringResource(R.string.mscumm_display), renderLabel)
                    KvLine(stringResource(R.string.mscumm_audio), selectedGame.musicDriver.uppercase())
                    if (selectedGame.gameMenuConfigKey != null) {
                        val useOriginal = selectedGame.originalGui ?: !prefs.modernGameMenus
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(6.dp))
                                .clickable { onToggleGameMenus(selectedGame) }
                                .padding(vertical = 2.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(stringResource(R.string.mscumm_game_menus_short), fontSize = 11.5.sp, color = c.textMuted)
                            Text(
                                text = if (useOriginal) stringResource(R.string.mscumm_game_menus_original) else stringResource(R.string.mscumm_game_menus_modern),
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = c.accentText
                            )
                        }
                    }
                    KvLine(stringResource(R.string.mscumm_folder), selectedGame.shortPath, monoAccent = true)
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 3.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = badgeText,
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = c.ok,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f)
                        )
                        Box(
                            modifier = Modifier
                                .height(26.dp)
                                .clip(RoundedCornerShape(FrdDimens.radiusControl))
                                .background(c.control)
                                .clickable { onAutoConfigGame(selectedGame) }
                                .padding(horizontal = 10.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = stringResource(R.string.mscumm_autoconfig_btn),
                                fontSize = 11.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = c.accentText
                            )
                        }
                    }
                }
            }

            // Disques / Multi-CD
            if (selectedGame != null) {
                DetailCard(title = stringResource(R.string.mscumm_cd_title)) {
                    if (selectedGame.cdPaths.isEmpty()) {
                        Text(stringResource(R.string.mscumm_cd_empty), fontSize = 11.sp, color = c.textMuted)
                    } else {
                        selectedGame.cdPaths.forEachIndexed { idx, cdPath ->
                            val shortName = remember(cdPath) { File(cdPath).name.ifEmpty { cdPath } }
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(6.dp))
                                    .background(c.control)
                                    .padding(horizontal = 8.dp, vertical = 5.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(4.dp))
                                        .background(c.accent)
                                        .padding(horizontal = 5.dp, vertical = 1.dp)
                                ) {
                                    Text("CD ${idx + 1}", fontSize = 9.5.sp, fontWeight = FontWeight.Bold, color = c.onAccent)
                                }
                                Text(
                                    text = shortName,
                                    fontSize = 11.5.sp,
                                    color = c.text,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f)
                                )
                                Box(
                                    modifier = Modifier
                                        .size(20.dp)
                                        .clip(CircleShape)
                                        .background(c.raised)
                                        .clickable {
                                            val updated = selectedGame.cdPaths.toMutableList().apply { removeAt(idx) }
                                            onUpdateCdPaths(selectedGame, updated)
                                        },
                                    contentAlignment = Alignment.Center
                                ) {
                                    Icon(Icons.Rounded.Close, contentDescription = null, tint = c.textMuted, modifier = Modifier.size(12.dp))
                                }
                            }
                        }
                    }
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 4.dp),
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(28.dp)
                                .clip(RoundedCornerShape(FrdDimens.radiusControl))
                                .background(c.control)
                                .clickable { cdPickerMode = false },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(stringResource(R.string.mscumm_cd_add_folder), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = c.text, maxLines = 1)
                        }
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(28.dp)
                                .clip(RoundedCornerShape(FrdDimens.radiusControl))
                                .background(c.control)
                                .clickable { cdPickerMode = true },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(stringResource(R.string.mscumm_cd_add_image), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = c.text, maxLines = 1)
                        }
                        Box(
                            modifier = Modifier
                                .height(28.dp)
                                .clip(RoundedCornerShape(FrdDimens.radiusControl))
                                .background(c.control)
                                .clickable { onDiscoverCdPaths(selectedGame) }
                                .padding(horizontal = 10.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(stringResource(R.string.mscumm_cd_auto), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = c.accentText, maxLines = 1)
                        }
                    }
                }
            }

            // Carte dédiée Stylet Huion PW510 (toujours visible)
            DetailCard(title = stringResource(R.string.mscumm_stylus_card)) {
                KvLine(
                    stringResource(R.string.mscumm_stylus_hover),
                    if (prefs.stylusHover) stringResource(R.string.mscumm_active) else stringResource(R.string.mscumm_inactive),
                    accentValue = prefs.stylusHover
                )
                val sideLabel = when (prefs.stylusSideAction) {
                    StylusSideAction.RIGHT_CLICK -> stringResource(R.string.mscumm_action_rclick)
                    StylusSideAction.MENU_F5 -> stringResource(R.string.mscumm_action_menu)
                    StylusSideAction.PAUSE -> stringResource(R.string.mscumm_action_pause)
                }
                KvLine(stringResource(R.string.mscumm_stylus_side), sideLabel)
                KvLine(
                    stringResource(R.string.mscumm_stylus_palm),
                    if (prefs.palmRejection) stringResource(R.string.mscumm_active) else stringResource(R.string.mscumm_inactive),
                    accentValue = prefs.palmRejection
                )
            }
        }
        }

        // ========== Assemblage selon la largeur ==========
        when {
            layoutWide -> Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                sidebarPanel(Modifier.width(224.dp))
                centerPanel(Modifier.weight(1f))
                detailPanel(Modifier.width(286.dp))
            }
            !layoutCompact -> Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                sidebarPanel(Modifier.width(190.dp))
                centerPanel(Modifier.weight(1f))
            }
            else -> centerPanel(Modifier.fillMaxSize())
        }
        if (!layoutWide && detailOpen && selectedGame != null) {
            Dialog(onDismissRequest = { detailOpen = false }, properties = DialogProperties(usePlatformDefaultWidth = false)) {
                Box(Modifier.fillMaxSize().systemBarsPadding().padding(10.dp), contentAlignment = Alignment.Center) {
                    detailPanel(Modifier.widthIn(max = 460.dp).fillMaxWidth())
                    Box(
                        modifier = Modifier
                            .align(Alignment.TopEnd)
                            .padding(6.dp)
                            .size(34.dp)
                            .clip(CircleShape)
                            .background(c.control)
                            .clickable { detailOpen = false },
                        contentAlignment = Alignment.Center
                    ) { Icon(Icons.Rounded.Close, contentDescription = null, tint = c.text, modifier = Modifier.size(18.dp)) }
                }
            }
        }
        if (layoutCompact && menuOpen) {
            Dialog(onDismissRequest = { menuOpen = false }, properties = DialogProperties(usePlatformDefaultWidth = false)) {
                Box(Modifier.fillMaxSize().systemBarsPadding().padding(10.dp), contentAlignment = Alignment.CenterStart) {
                    sidebarPanel(Modifier.widthIn(max = 300.dp).fillMaxWidth())
                }
            }
        }
    }

    val pickImage = cdPickerMode
    if (pickImage != null && selectedGame != null) {
        CdPathPickerDialog(
            initialDir = File(selectedGame.path).takeIf { it.isDirectory } ?: HuionPaths.gamesDir,
            pickImage = pickImage,
            onDismiss = { cdPickerMode = null },
            onSelect = { chosen ->
                val updated = (selectedGame.cdPaths + chosen).distinct()
                onUpdateCdPaths(selectedGame, updated)
                cdPickerMode = null
            }
        )
    }
}

@Composable
private fun CdPathPickerDialog(
    initialDir: File,
    pickImage: Boolean,
    onDismiss: () -> Unit,
    onSelect: (String) -> Unit
) {
    val c = LocalFrdColors.current
    var currentDir by remember(initialDir) { mutableStateOf(initialDir) }
    val entries by produceState<List<File>>(emptyList(), currentDir, pickImage) {
        value = withContext(Dispatchers.IO) {
            val list = currentDir.listFiles()?.toList().orEmpty()
            list.filter { f ->
                if (f.name.startsWith(".")) return@filter false
                if (f.isDirectory) return@filter true
                if (!pickImage) return@filter false
                val low = f.name.lowercase()
                low.endsWith(".iso") || low.endsWith(".bin")
            }.sortedWith(compareByDescending<File> { it.isDirectory }.thenBy { it.name.lowercase() })
        }
    }

    Dialog(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier
                .width(460.dp)
                .heightIn(max = 480.dp)
                .clip(RoundedCornerShape(FrdDimens.radiusPanel))
                .background(c.raised)
                .border(0.5.dp, c.border, RoundedCornerShape(FrdDimens.radiusPanel))
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Text(
                text = stringResource(if (pickImage) R.string.mscumm_cd_picker_image else R.string.mscumm_cd_picker_folder),
                fontSize = 15.sp,
                fontWeight = FontWeight.Bold,
                color = c.text
            )
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                val parent = currentDir.parentFile
                val canGoUp = parent != null && parent.canRead() &&
                    parent.canonicalPath.startsWith("/storage/emulated/0")
                if (canGoUp && parent != null) {
                    Box(
                        modifier = Modifier
                            .size(28.dp)
                            .clip(RoundedCornerShape(6.dp))
                            .background(c.control)
                            .clickable { currentDir = parent },
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Rounded.ArrowUpward, contentDescription = null, tint = c.text, modifier = Modifier.size(16.dp))
                    }
                }
                Text(
                    text = currentDir.absolutePath.removePrefix("/storage/emulated/0"),
                    fontSize = 11.5.sp,
                    fontFamily = FontFamily.Monospace,
                    color = c.accentText,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f)
                )
            }

            LazyColumn(
                modifier = Modifier
                    .weight(1f, fill = false)
                    .heightIn(min = 160.dp, max = 300.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                items(entries, key = { it.absolutePath }) { f ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(FrdDimens.radiusRow))
                            .background(c.control)
                            .clickable {
                                if (f.isDirectory) {
                                    currentDir = f
                                } else {
                                    onSelect(f.absolutePath)
                                }
                            }
                            .padding(horizontal = 10.dp, vertical = 8.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(
                            imageVector = if (f.isDirectory) Icons.Rounded.Folder else Icons.Rounded.Album,
                            contentDescription = null,
                            tint = if (f.isDirectory) c.accentText else c.ok,
                            modifier = Modifier.size(16.dp)
                        )
                        Text(f.name, fontSize = 12.5.sp, color = c.text, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
            }

            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                Box(
                    modifier = Modifier
                        .height(34.dp)
                        .clip(RoundedCornerShape(FrdDimens.radiusControl))
                        .background(c.control)
                        .clickable(onClick = onDismiss)
                        .padding(horizontal = 14.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(stringResource(R.string.mscumm_cancel), fontSize = 12.sp, fontWeight = FontWeight.Medium, color = c.text)
                }
                if (!pickImage) {
                    Spacer(Modifier.width(8.dp))
                    Box(
                        modifier = Modifier
                            .height(34.dp)
                            .clip(RoundedCornerShape(FrdDimens.radiusControl))
                            .background(c.accent)
                            .clickable { onSelect(currentDir.absolutePath) }
                            .padding(horizontal = 14.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(stringResource(R.string.mscumm_cd_use_this_folder), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = c.onAccent)
                    }
                }
            }
        }
    }
}

@Composable
private fun SectionHeader(title: String) {
    val c = LocalFrdColors.current
    Text(
        text = title.uppercase(),
        fontSize = 10.5.sp,
        fontWeight = FontWeight.SemiBold,
        letterSpacing = 0.5.sp,
        color = c.textMuted,
        modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp)
    )
}

@Composable
private fun SideNavRow(label: String, count: Int, selected: Boolean, onClick: () -> Unit) {
    val c = LocalFrdColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .height(28.dp)
            .clip(RoundedCornerShape(FrdDimens.radiusRow))
            .background(if (selected) c.selected else androidx.compose.ui.graphics.Color.Transparent)
            .clickable(onClick = onClick)
            .padding(horizontal = 9.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(label, fontSize = 12.sp, fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Medium, color = c.text, maxLines = 1)
        Text("$count", fontSize = 11.sp, color = c.textMuted)
    }
}

@Composable
private fun SegChip(label: String, active: Boolean, onClick: () -> Unit) {
    val c = LocalFrdColors.current
    Box(
        modifier = Modifier
            .height(26.dp)
            .clip(CircleShape)
            .background(if (active) c.accent else androidx.compose.ui.graphics.Color.Transparent)
            .clickable(onClick = onClick)
            .padding(horizontal = 11.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(label, fontSize = 11.5.sp, fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium, color = if (active) c.onAccent else c.textMuted)
    }
}

@Composable
private fun GameListRow(game: ScummGame, selected: Boolean, onClick: () -> Unit) {
    val c = LocalFrdColors.current
    val sw = game.category.pastel()
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(FrdDimens.radiusRow))
            .background(if (selected) c.selected else androidx.compose.ui.graphics.Color.Transparent)
            .clickable(onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            modifier = Modifier
                .size(38.dp)
                .clip(RoundedCornerShape(FrdDimens.radiusControl))
                .background(sw.fill),
            contentAlignment = Alignment.Center
        ) {
            Text(game.monogram, fontSize = 12.5.sp, fontWeight = FontWeight.Bold, color = sw.ink)
        }
        Column(modifier = Modifier.weight(1f)) {
            Text(game.title, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = c.text, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text("${game.platform} · ${game.language}", fontSize = 11.5.sp, color = c.textMuted, maxLines = 1)
        }
        Box(
            modifier = Modifier
                .clip(CircleShape)
                .background(if (c.isDark) c.control else sw.fill)
                .padding(horizontal = 8.dp, vertical = 2.dp)
        ) {
            Text(
                text = game.category.label,
                fontSize = 10.5.sp,
                fontWeight = FontWeight.SemiBold,
                color = if (c.isDark) sw.fill else sw.ink
            )
        }
    }
}

@Composable
private fun GameGridTile(game: ScummGame, selected: Boolean, onClick: () -> Unit) {
    val c = LocalFrdColors.current
    val sw = game.category.pastel()
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(FrdDimens.radiusRow))
            .background(if (selected) c.selected else c.raised)
            .clickable(onClick = onClick)
            .padding(10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .clip(RoundedCornerShape(FrdDimens.radiusControl))
                    .background(sw.fill),
                contentAlignment = Alignment.Center
            ) {
                Text(game.monogram, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = sw.ink)
            }
            Text(game.title, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = c.text, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        Box(
            modifier = Modifier
                .clip(CircleShape)
                .background(if (c.isDark) c.control else sw.fill)
                .padding(horizontal = 8.dp, vertical = 2.dp)
        ) {
            Text(game.category.label, fontSize = 10.sp, fontWeight = FontWeight.SemiBold, color = if (c.isDark) sw.fill else sw.ink)
        }
    }
}

@Composable
private fun DetailCard(title: String, content: @Composable ColumnScope.() -> Unit) {
    val c = LocalFrdColors.current
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(FrdDimens.radiusControl))
            .background(c.card)
            .border(0.5.dp, c.border, RoundedCornerShape(FrdDimens.radiusControl))
            .padding(10.dp),
        verticalArrangement = Arrangement.spacedBy(5.dp)
    ) {
        Text(title.uppercase(), fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 0.4.sp, color = c.textMuted)
        content()
    }
}

@Composable
private fun KvLine(label: String, value: String, monoAccent: Boolean = false, accentValue: Boolean = false) {
    val c = LocalFrdColors.current
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(label, fontSize = 11.5.sp, color = c.textMuted)
        Spacer(Modifier.width(8.dp))
        Text(
            text = value,
            fontSize = if (monoAccent) 10.5.sp else 11.5.sp,
            fontFamily = if (monoAccent) FontFamily.Monospace else FontFamily.Default,
            fontWeight = FontWeight.SemiBold,
            color = if (monoAccent || accentValue) c.accentText else c.text,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}
