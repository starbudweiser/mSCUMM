package fr.stephan.mscumm.ui

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.runtime.*
import fr.stephan.mscumm.data.*
import org.scummvm.scummvm.R

@Composable
fun SettingsScreen(
    prefs: HuionPrefs,
    optimalDb: OptimalConfigDatabase,
    dbStatusText: String?,
    dbUpdating: Boolean,
    hasStorageAccess: Boolean,
    onUpdatePrefs: (HuionPrefs) -> Unit,
    onUpdateDatabase: () -> Unit,
    onOptimizeAllGames: () -> Unit,
    onPickGamesFolder: () -> Unit,
    onRequestStorage: () -> Unit,
    onBack: () -> Unit
) {
    val c = LocalFrdColors.current
    val ctx = LocalContext.current

    // Écran large : colonne d'identité à gauche ; écran étroit (téléphone) : bandeau au-dessus des réglages.
    BoxWithConstraints(
        modifier = Modifier
            .fillMaxSize()
            .background(c.bg)
            .systemBarsPadding()
            .padding(8.dp)
    ) {
        val narrow = maxWidth < 520.dp
        // Colonne gauche
        val leftPanel: @Composable (Modifier) -> Unit = { panelMod ->
        Column(
            modifier = panelMod
                .clip(RoundedCornerShape(FrdDimens.radiusPanel))
                .background(c.raised)
                .border(0.5.dp, c.border, RoundedCornerShape(FrdDimens.radiusPanel))
                .padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Box(modifier = Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                Image(
                    painter = painterResource(R.drawable.mscumm_logo),
                    contentDescription = "mSCUMM",
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.height(if (narrow) 56.dp else 84.dp)
                )
            }
            HorizontalDivider(thickness = 0.5.dp, color = c.border)
            if (!narrow) {
                BrandedAppName(fontSize = 14.sp)
                Text(stringResource(R.string.mscumm_about_authors), fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.text)
                Text(stringResource(R.string.mscumm_about_license), fontSize = 11.sp, color = c.textMuted)
                Text(
                    text = "♥ " + stringResource(R.string.mscumm_about_support),
                    fontSize = 11.5.sp,
                    color = c.accentText,
                    textDecoration = TextDecoration.Underline,
                    modifier = Modifier.clickable {
                        ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://github.com/sponsors/starbudweiser")))
                    }
                )
            }
            if (!narrow) Spacer(Modifier.weight(1f))
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(38.dp)
                    .clip(RoundedCornerShape(FrdDimens.radiusControl))
                    .background(c.control)
                    .clickable(onClick = onBack),
                contentAlignment = Alignment.Center
            ) {
                Text("← " + stringResource(R.string.mscumm_back_library), fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = c.text)
            }
        }
        }

        // Corps réglages
        val bodyPanel: @Composable (Modifier) -> Unit = { panelMod ->
        Column(
            modifier = panelMod
                .fillMaxHeight()
                .clip(RoundedCornerShape(FrdDimens.radiusPanel))
                .background(c.card)
                .border(0.5.dp, c.border, RoundedCornerShape(FrdDimens.radiusPanel))
                .padding(18.dp)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text(stringResource(R.string.mscumm_settings_stylus_title), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = c.text)

            SettingsGroup {
                SwitchRow(
                    title = stringResource(R.string.mscumm_stylus_hover),
                    hint = stringResource(R.string.mscumm_settings_hover_desc),
                    checked = prefs.stylusHover
                ) { onUpdatePrefs(prefs.copy(stylusHover = it)) }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                AdaptiveRow(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)
                ) { w ->
                    Column(modifier = w) {
                        Text(stringResource(R.string.mscumm_stylus_side), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
                        Text(stringResource(R.string.mscumm_settings_side_desc), fontSize = 11.5.sp, color = c.textMuted)
                    }
                    PillSelector(
                        options = listOf(
                            StylusSideAction.RIGHT_CLICK to stringResource(R.string.mscumm_action_rclick),
                            StylusSideAction.MENU_F5 to stringResource(R.string.mscumm_action_menu),
                            StylusSideAction.PAUSE to stringResource(R.string.mscumm_action_pause)
                        ),
                        selected = prefs.stylusSideAction
                    ) { onUpdatePrefs(prefs.copy(stylusSideAction = it)) }
                }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                SwitchRow(
                    title = stringResource(R.string.mscumm_stylus_palm),
                    hint = stringResource(R.string.mscumm_settings_palm_desc),
                    checked = prefs.palmRejection
                ) { onUpdatePrefs(prefs.copy(palmRejection = it)) }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                SwitchRow(
                    title = stringResource(R.string.mscumm_settings_touch_fallback),
                    hint = stringResource(R.string.mscumm_settings_touch_desc),
                    checked = prefs.touchFallback
                ) { onUpdatePrefs(prefs.copy(touchFallback = it)) }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                AdaptiveRow(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)
                ) { w ->
                    Column(modifier = w) {
                        Text(stringResource(R.string.mscumm_settings_hud), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
                        Text(stringResource(R.string.mscumm_settings_hud_desc), fontSize = 11.5.sp, color = c.textMuted)
                    }
                    PillSelector(
                        options = listOf(
                            HudMode.VISIBLE to stringResource(R.string.mscumm_hud_visible),
                            HudMode.COLLAPSED to stringResource(R.string.mscumm_hud_collapsed),
                            HudMode.HIDDEN to stringResource(R.string.mscumm_hud_hidden)
                        ),
                        selected = prefs.hudMode
                    ) { onUpdatePrefs(prefs.copy(hudMode = it)) }
                }
            }

            UpdateSection()

            // Base de configurations optimales
            Text(stringResource(R.string.mscumm_db_title).uppercase(), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = c.textMuted)
            SettingsGroup {
                SwitchRow(
                    title = stringResource(R.string.mscumm_db_auto_detect),
                    hint = stringResource(R.string.mscumm_db_auto_detect_desc),
                    checked = prefs.autoDetectOnLaunch
                ) { onUpdatePrefs(prefs.copy(autoDetectOnLaunch = it)) }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                SwitchRow(
                    title = stringResource(R.string.mscumm_db_auto_config),
                    hint = stringResource(R.string.mscumm_db_auto_config_desc),
                    checked = prefs.autoConfigureOnDetect
                ) { onUpdatePrefs(prefs.copy(autoConfigureOnDetect = it)) }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                AdaptiveRow(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)
                ) { w ->
                    Column(modifier = w.padding(end = 10.dp)) {
                        Text(
                            text = stringResource(
                                R.string.mscumm_db_summary,
                                optimalDb.version,
                                optimalDb.updatedAt,
                                optimalDb.gamesCount,
                                optimalDb.enginesCount
                            ),
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Medium,
                            color = c.text
                        )
                        if (dbStatusText != null) {
                            Text(dbStatusText, fontSize = 11.sp, color = c.accentText)
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(
                            modifier = Modifier
                                .height(30.dp)
                                .clip(RoundedCornerShape(FrdDimens.radiusControl))
                                .background(c.control)
                                .clickable(onClick = onOptimizeAllGames)
                                .padding(horizontal = 11.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(stringResource(R.string.mscumm_db_optimize_all), fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.text)
                        }
                        Box(
                            modifier = Modifier
                                .height(30.dp)
                                .clip(RoundedCornerShape(FrdDimens.radiusControl))
                                .background(c.accent)
                                .clickable(enabled = !dbUpdating, onClick = onUpdateDatabase)
                                .padding(horizontal = 11.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = if (dbUpdating) "…" else stringResource(R.string.mscumm_db_update),
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = c.onAccent
                            )
                        }
                    }
                }
            }

            // Stockage local + Thème
            Text(stringResource(R.string.mscumm_settings_storage).uppercase(), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = c.textMuted)
            SettingsGroup {
                AdaptiveRow(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)
                ) { w ->
                    Column(modifier = w.padding(end = 10.dp)) {
                        Text(stringResource(R.string.mscumm_render_title), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
                        Text(stringResource(R.string.mscumm_render_desc), fontSize = 11.5.sp, color = c.textMuted)
                    }
                    PillSelector(
                        options = listOf(
                            RenderMode.CLASSIC to stringResource(R.string.mscumm_render_classic),
                            RenderMode.GOUACHE to stringResource(R.string.mscumm_render_gouache),
                            RenderMode.HD2D to stringResource(R.string.mscumm_render_hd2d),
                            RenderMode.GOUACHE_HD2D to stringResource(R.string.mscumm_render_gouache_hd2d)
                        ),
                        selected = prefs.renderMode
                    ) { onUpdatePrefs(prefs.copy(renderMode = it)) }
                }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                AdaptiveRow(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)
                ) { w ->
                    Column(modifier = w.padding(end = 10.dp)) {
                        Text(stringResource(R.string.mscumm_scaler_title), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
                        Text(stringResource(R.string.mscumm_scaler_desc), fontSize = 11.5.sp, color = c.textMuted)
                    }
                    PillSelector(
                        options = listOf(
                            "normal|1" to stringResource(R.string.mscumm_scaler_normal),
                            "hq|2" to "HQ2x",
                            "hq|3" to "HQ3x",
                            "advmame|2" to "AdvMAME",
                            "supereagle|2" to "SuperEagle",
                            "sai|2" to "2xSaI"
                        ),
                        selected = "${prefs.scaler}|${prefs.scaleFactor}"
                    ) { choice ->
                        val parts = choice.split("|")
                        onUpdatePrefs(prefs.copy(
                            scaler = parts.getOrNull(0) ?: "normal",
                            scaleFactor = parts.getOrNull(1)?.toIntOrNull() ?: 1
                        ))
                    }
                }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                AdaptiveRow(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)
                ) { w ->
                    Column(modifier = w.padding(end = 10.dp)) {
                        Text(stringResource(R.string.mscumm_shader_title), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
                        Text(stringResource(R.string.mscumm_shader_desc), fontSize = 11.5.sp, color = c.textMuted)
                    }
                    PillSelector(
                        options = listOf(
                            "" to stringResource(R.string.mscumm_shader_none),
                            "xbrz/xbrz-freescale.glslp" to "xBRZ",
                            "scalefx/scalefx.glslp" to "ScaleFX",
                            "crt/crt-lottes.glslp" to "CRT Lottes",
                            "crt/crt-geom.glslp" to "CRT Geom",
                            "cel/advcartoon.glslp" to "Cartoon"
                        ),
                        selected = prefs.shader
                    ) { onUpdatePrefs(prefs.copy(shader = it)) }
                }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                AdaptiveRow(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)
                ) { w ->
                    Column(modifier = w.padding(end = 10.dp)) {
                        Text(stringResource(R.string.mscumm_game_menus_title), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
                        Text(stringResource(R.string.mscumm_game_menus_desc), fontSize = 11.5.sp, color = c.textMuted)
                    }
                    PillSelector(
                        options = listOf(
                            true to stringResource(R.string.mscumm_game_menus_modern),
                            false to stringResource(R.string.mscumm_game_menus_original)
                        ),
                        selected = prefs.modernGameMenus
                    ) { onUpdatePrefs(prefs.copy(modernGameMenus = it)) }
                }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                SwitchRow(
                    title = stringResource(R.string.mscumm_translation_title),
                    hint = stringResource(R.string.mscumm_translation_desc),
                    checked = prefs.liveTranslation
                ) { onUpdatePrefs(prefs.copy(liveTranslation = it)) }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                AdaptiveRow(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)
                ) { w ->
                    Column(modifier = w.padding(end = 10.dp)) {
                        Text(stringResource(R.string.mscumm_settings_games_dir), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
                        Text(prefs.gamesDirPath, fontSize = 11.sp, fontFamily = FontFamily.Monospace, color = c.accentText)
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .height(28.dp)
                                .clip(RoundedCornerShape(FrdDimens.radiusControl))
                                .background(c.control)
                                .clickable(onClick = onPickGamesFolder)
                                .padding(horizontal = 10.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(stringResource(R.string.mscumm_choose_scan), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = c.text)
                        }
                        Box(
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(if (hasStorageAccess) c.ok else c.accent)
                                .clickable(enabled = !hasStorageAccess, onClick = onRequestStorage)
                                .padding(horizontal = 10.dp, vertical = 5.dp)
                        ) {
                            Text(
                                text = if (hasStorageAccess) stringResource(R.string.mscumm_perm_granted) else stringResource(R.string.mscumm_perm_needed),
                                fontSize = 11.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = c.onAccent
                            )
                        }
                    }
                }

                HorizontalDivider(thickness = 0.5.dp, color = c.border)

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 14.dp, vertical = 10.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(stringResource(R.string.mscumm_settings_theme), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
                    PillSelector(
                        options = listOf(
                            ThemeMode.DARK to stringResource(R.string.mscumm_theme_dark),
                            ThemeMode.LIGHT to stringResource(R.string.mscumm_theme_light),
                            ThemeMode.AUTO to stringResource(R.string.mscumm_theme_auto)
                        ),
                        selected = prefs.themeMode
                    ) { onUpdatePrefs(prefs.copy(themeMode = it)) }
                }
            }
            if (narrow) {
                // Sur écran étroit, les crédits passent en bas des réglages (le bandeau reste court).
                BrandedAppName(fontSize = 14.sp)
                Text(stringResource(R.string.mscumm_about_authors), fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = c.text)
                Text(stringResource(R.string.mscumm_about_license), fontSize = 11.sp, color = c.textMuted)
                Text(
                    text = "♥ " + stringResource(R.string.mscumm_about_support),
                    fontSize = 11.5.sp,
                    color = c.accentText,
                    textDecoration = TextDecoration.Underline,
                    modifier = Modifier.clickable {
                        ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://github.com/sponsors/starbudweiser")))
                    }
                )
            }
        }
        }

        CompositionLocalProvider(LocalNarrow provides narrow) {
            if (narrow) {
                Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    leftPanel(Modifier.fillMaxWidth())
                    bodyPanel(Modifier.weight(1f).fillMaxWidth())
                }
            } else {
                Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    leftPanel(Modifier.width(220.dp).fillMaxHeight())
                    bodyPanel(Modifier.weight(1f))
                }
            }
        }
    }
}

private val LocalNarrow = compositionLocalOf { false }

/** Ligne de réglage : texte à gauche et commande à droite ; sur écran étroit, la commande passe sous le texte. */
@Composable
private fun AdaptiveRow(modifier: Modifier, content: @Composable (Modifier) -> Unit) {
    if (LocalNarrow.current) {
        Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(8.dp)) { content(Modifier.fillMaxWidth()) }
    } else {
        Row(modifier = modifier, horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            content(Modifier.weight(1f))
        }
    }
}

@Composable
private fun SettingsGroup(content: @Composable ColumnScope.() -> Unit) {
    val c = LocalFrdColors.current
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(FrdDimens.radiusPanel))
            .background(c.raised)
            .border(0.5.dp, c.border, RoundedCornerShape(FrdDimens.radiusPanel)),
        content = content
    )
}

@Composable
private fun SwitchRow(title: String, hint: String, checked: Boolean, onCheckedChange: (Boolean) -> Unit) {
    val c = LocalFrdColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 14.dp, vertical = 10.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f).padding(end = 12.dp)) {
            Text(title, fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
            Text(hint, fontSize = 11.5.sp, color = c.textMuted)
        }
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = c.onAccent,
                checkedTrackColor = c.accent,
                uncheckedThumbColor = c.textMuted,
                uncheckedTrackColor = c.control
            )
        )
    }
}

@Composable
private fun <T> PillSelector(options: List<Pair<T, String>>, selected: T, onSelect: (T) -> Unit) {
    val c = LocalFrdColors.current
    Row(
        modifier = Modifier
            .clip(CircleShape)
            .background(c.control)
            .padding(2.dp),
        horizontalArrangement = Arrangement.spacedBy(2.dp)
    ) {
        for ((value, label) in options) {
            val on = value == selected
            Box(
                modifier = Modifier
                    .height(28.dp)
                    .clip(CircleShape)
                    .background(if (on) c.accent else androidx.compose.ui.graphics.Color.Transparent)
                    .clickable { onSelect(value) }
                    .padding(horizontal = 10.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(label, fontSize = 11.5.sp, fontWeight = if (on) FontWeight.SemiBold else FontWeight.Medium, color = if (on) c.onAccent else c.textMuted)
            }
        }
    }
}

@Composable
private fun UpdateSection() {
    val c = LocalFrdColors.current
    val ctx = LocalContext.current
    var auto by remember { mutableStateOf(Updater.isAuto(ctx)) }
    val state = Updater.state

    Text(stringResource(R.string.mscumm_update_title).uppercase(), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = c.textMuted)
    SettingsGroup {
        SwitchRow(
            title = stringResource(R.string.mscumm_update_auto),
            hint = stringResource(R.string.mscumm_update_auto_desc),
            checked = auto
        ) {
            auto = it
            Updater.setAuto(ctx, it)
        }
        HorizontalDivider(thickness = 0.5.dp, color = c.border)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 14.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(stringResource(R.string.mscumm_update_current, Updater.currentVersion(ctx)), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = c.text)
                val status = updateStatus(state)
                if (status != null) Text(status, fontSize = 11.5.sp, color = c.accentText)
            }
            val available = state is UpdateState.Available
            Box(
                modifier = Modifier
                    .height(30.dp)
                    .clip(RoundedCornerShape(FrdDimens.radiusControl))
                    .background(c.accent)
                    .clickable { if (available) Updater.install(ctx) else Updater.check(ctx) }
                    .padding(horizontal = 11.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    stringResource(if (available) R.string.mscumm_update_install else R.string.mscumm_update_check),
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = c.onAccent
                )
            }
        }
    }
}
