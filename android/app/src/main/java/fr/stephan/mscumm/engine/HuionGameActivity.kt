package fr.stephan.mscumm.engine

import android.content.pm.ActivityInfo
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.PointerIcon
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import fr.stephan.mscumm.data.HudMode
import fr.stephan.mscumm.data.HuionPrefs
import fr.stephan.mscumm.data.RenderMode
import fr.stephan.mscumm.data.ScummIniStore
import fr.stephan.mscumm.input.StylusInputController
import org.scummvm.scummvm.R
import org.scummvm.scummvm.ScummVM
import org.scummvm.scummvm.ScummVMActivity

/**
 * Hôte natif ScummVM pour la Huion Note E (1920×1200 · 16:10) :
 * - Branche le StylusInputController (PW510 survol, bouton latéral, rejet de paume).
 * - Ajoute les deux barres rapides Flat Round Doux dans les marges noires 16:10 autour des jeux 4:3.
 */
class HuionGameActivity : ScummVMActivity() {
    private var stylusController: StylusInputController? = null
    private var leftRail: LinearLayout? = null
    private var rightRail: LinearLayout? = null
    private var hudRestorePill: TextView? = null
    private var pwBadge: TextView? = null
    private var renderBtn: TextView? = null
    private var aspectBtn: TextView? = null
    private var currentRenderMode: RenderMode = RenderMode.CLASSIC
    private var stretchFill = false
    private var hudCollapsed = false
    private var vkbVisible = false
    private var azertyOverlay: LinearLayout? = null
    private var shiftActive = false
    private var shiftKeyBtn: TextView? = null
    private val azertyLetterButtons = mutableListOf<Pair<TextView, Char>>()

    override fun setRequestedOrientation(requestedOrientation: Int) {
        // Verrouille le mode paysage 16:10 sur Huion Note E
        super.setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE)
        super.onCreate(savedInstanceState)
        enableImmersiveFullscreen()

        val isScanOnly = intent.getBooleanExtra("mscumm_scan_only", false)
        val store = ScummIniStore(this)
        val prefs = store.loadPrefs()
        currentRenderMode = prefs.renderMode
        stretchFill = !prefs.aspectRatio43
        if (!isScanOnly) {
            try {
                ScummVM.setMSCUMMRenderMode(currentRenderMode.nativeId)
            } catch (_: Throwable) {}
        }

        val vm = getScummVMBridge()
        val ev = getScummVMEventsBridge()
        val surface = getMainSurfaceBridge()

        if (vm != null && ev != null && surface != null) {
            val ctrl = StylusInputController(
                vm,
                ev,
                prefs,
                onStylusActiveChangedRaw = { active ->
                    runOnUiThread { updateStylusBadge(active) }
                },
                onCursorHiddenChanged = { hidden ->
                    runOnUiThread { applySystemCursorHidden(surface, hidden) }
                }
            )
            stylusController = ctrl
            surface.setOnHoverListener(ctrl)
            surface.setOnTouchListener(ctrl)
        }

        if (isScanOnly) {
            installScanOverlay()
        } else if (prefs.hudMode != HudMode.HIDDEN) {
            // Les rails (72 dp de chaque côté) ne tiennent que sur un écran plus large que 4:3 :
            // sinon (tablette 4:3, petit écran) ils masqueraient le jeu et démarrent repliés.
            val screen = resources.displayMetrics
            val marginDp = (screen.widthPixels - screen.heightPixels * 4f / 3f) / 2f / screen.density
            hudCollapsed = (prefs.hudMode == HudMode.COLLAPSED) || marginDp < 64f
            installSideHudRails(prefs)
        } else {
            applyEffectiveStretchFill()
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) enableImmersiveFullscreen()
    }

    private fun enableImmersiveFullscreen() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        val controller = WindowInsetsControllerCompat(window, window.decorView)
        controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        controller.hide(WindowInsetsCompat.Type.systemBars())
    }

    override fun onPause() {
        super.onPause()
        try { stylusController?.reset() } catch (_: Throwable) {}
        try {
            ScummVM.setMSCUMMCursorHidden(false)
        } catch (_: Throwable) {}
    }

    override fun onDestroy() {
        try {
            ScummVM.setMSCUMMCursorHidden(false)
        } catch (_: Throwable) {}
        super.onDestroy()
    }

    private fun applySystemCursorHidden(surface: View, hidden: Boolean) {
        val icon = PointerIcon.getSystemIcon(
            this,
            if (hidden) PointerIcon.TYPE_NULL else PointerIcon.TYPE_ARROW
        )
        surface.pointerIcon = icon
        window?.decorView?.pointerIcon = icon
    }

    private fun installScanOverlay() {
        val root = findViewById<ViewGroup>(android.R.id.content) ?: return
        val scannedPath = intent.getStringArrayExtra("mscumm_args")
            ?.firstOrNull { it.startsWith("--path=") }
            ?.removePrefix("--path=")
            ?: ""

        val overlay = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#131316"))
            isClickable = true
            isFocusable = true
        }
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            minimumWidth = dp(340)
            setPadding(dp(28), dp(24), dp(28), dp(24))
            background = GradientDrawable().apply {
                cornerRadius = dp(10).toFloat()
                setColor(Color.parseColor("#1C1C1F"))
                setStroke(1, Color.parseColor("#22FFFFFF"))
            }
        }
        val spinner = ProgressBar(this).apply {
            isIndeterminate = true
            indeterminateTintList = android.content.res.ColorStateList.valueOf(Color.parseColor("#86E39B"))
        }
        val title = TextView(this).apply {
            text = getString(R.string.mscumm_scanning_title)
            setTextColor(Color.parseColor("#E8E8ED"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            gravity = Gravity.CENTER
            setPadding(0, dp(14), 0, dp(4))
        }
        val sub = TextView(this).apply {
            text = scannedPath
            setTextColor(Color.parseColor("#9A9AA6"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            gravity = Gravity.CENTER
        }
        val logo = android.widget.ImageView(this).apply {
            setImageResource(R.drawable.mscumm_logo)
            adjustViewBounds = true
        }
        card.addView(logo, LinearLayout.LayoutParams(dp(150), LinearLayout.LayoutParams.WRAP_CONTENT).apply { bottomMargin = dp(14) })
        card.addView(spinner)
        card.addView(title, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        if (scannedPath.isNotEmpty()) card.addView(sub)

        overlay.addView(
            card,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
            )
        )
        root.addView(
            overlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
    }

    private fun updateStylusBadge(active: Boolean) {
        val badge = pwBadge ?: return
        val bg = GradientDrawable().apply {
            cornerRadius = dp(10).toFloat()
            setColor(if (active) Color.parseColor("#86E39B") else Color.parseColor("#232327"))
        }
        badge.background = bg
        badge.setTextColor(if (active) Color.parseColor("#0A3517") else Color.parseColor("#E8E8ED"))
    }

    private fun installSideHudRails(prefs: HuionPrefs) {
        val root = findViewById<ViewGroup>(android.R.id.content) ?: return

        val left = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(8), dp(12), dp(8), dp(12))
        }
        val right = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(8), dp(12), dp(8), dp(12))
        }

        val pw = makeHudButton("PEN", accent = true) {}
        pwBadge = pw
        left.addView(pw, hudBtnParams())
        val rBtn = makeHudButton(renderShortLabel(currentRenderMode), highlight = currentRenderMode != RenderMode.CLASSIC) {
            cycleRenderModeLive()
        }
        renderBtn = rBtn
        left.addView(rBtn, hudBtnParams())
        if (intent.getStringExtra("mscumm_engine") == "scumm") {
            left.addView(makeHudButton(getString(R.string.mscumm_hud_objects)) {
                stylusController?.sendKeyTap(KeyEvent.KEYCODE_O, 'o'.code, KeyEvent.META_ALT_ON)
            }, hudBtnParams())
        }
        if (intent.getStringExtra("mscumm_engine") in listOf("sci", "scumm")) {
            left.addView(makeHudButton(getString(R.string.mscumm_hud_rewind)) {
                stylusController?.sendKeyTap(KeyEvent.KEYCODE_R, 'r'.code, KeyEvent.META_ALT_ON)
            }, hudBtnParams())
        }
        left.addView(makeHudButton(getString(R.string.mscumm_hud_save)) {
            stylusController?.sendKeyTap(KeyEvent.KEYCODE_F5)
        }, hudBtnParams())
        left.addView(makeHudButton(getString(R.string.mscumm_hud_keyboard)) {
            toggleAzertyKeyboard()
        }, hudBtnParams())

        right.addView(makeHudButton(getString(R.string.mscumm_hud_menu)) {
            stylusController?.sendKeyTap(KeyEvent.KEYCODE_F5)
        }, hudBtnParams())
        val aBtn = makeHudButton(if (stretchFill) "16:10" else "4:3", highlight = stretchFill) {
            toggleStretchFillLive()
        }
        aspectBtn = aBtn
        right.addView(aBtn, hudBtnParams())
        right.addView(makeHudButton(getString(R.string.mscumm_hud_hide)) {
            toggleHudVisibility()
        }, hudBtnParams())
        right.addView(makeHudButton(getString(R.string.mscumm_hud_quit), danger = true) {
            finish()
        }, hudBtnParams())

        val lpLeft = FrameLayout.LayoutParams(dp(72), FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.START or Gravity.CENTER_VERTICAL)
        val lpRight = FrameLayout.LayoutParams(dp(72), FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.END or Gravity.CENTER_VERTICAL)

        root.addView(left, lpLeft)
        root.addView(right, lpRight)
        leftRail = left
        rightRail = right

        val pill = TextView(this).apply {
            text = "HUD"
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 10f)
            setTextColor(Color.parseColor("#E8E8ED"))
            alpha = 0.55f
            background = GradientDrawable().apply {
                cornerRadius = dp(10).toFloat()
                setColor(Color.parseColor("#1C1C1F"))
                setStroke(1, Color.parseColor("#33FFFFFF"))
            }
            setPadding(dp(10), dp(6), dp(10), dp(6))
            setOnClickListener { toggleHudVisibility() }
        }
        val lpPill = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.WRAP_CONTENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.END or Gravity.TOP
        ).apply {
            topMargin = dp(12)
            marginEnd = dp(12)
        }
        root.addView(pill, lpPill)
        hudRestorePill = pill

        applyHudCollapsedState()
    }

    private fun renderShortLabel(mode: RenderMode): String = when (mode) {
        RenderMode.CLASSIC -> getString(R.string.mscumm_render_classic)
        RenderMode.GOUACHE -> getString(R.string.mscumm_render_gouache)
        RenderMode.HD2D -> getString(R.string.mscumm_render_hd2d)
        RenderMode.GOUACHE_HD2D -> getString(R.string.mscumm_render_gouache_hd2d)
    }

    private fun cycleRenderModeLive() {
        val next = currentRenderMode.next()
        currentRenderMode = next
        try {
            ScummVM.setMSCUMMRenderMode(next.nativeId)
        } catch (_: Throwable) {}
        val store = ScummIniStore(this)
        store.savePrefs(store.loadPrefs().copy(renderMode = next))
        renderBtn?.let { btn ->
            btn.text = renderShortLabel(next)
            val active = next != RenderMode.CLASSIC
            btn.background = GradientDrawable().apply {
                cornerRadius = dp(10).toFloat()
                setColor(if (active) Color.parseColor("#8EE6AD") else Color.parseColor("#1C1C1F"))
                if (!active) setStroke(1, Color.parseColor("#22FFFFFF"))
            }
            btn.setTextColor(if (active) Color.parseColor("#0E331C") else Color.parseColor("#E8E8ED"))
        }
    }

    private fun toggleStretchFillLive() {
        stretchFill = !stretchFill
        applyEffectiveStretchFill()
        val store = ScummIniStore(this)
        store.savePrefs(store.loadPrefs().copy(aspectRatio43 = !stretchFill))
        aspectBtn?.let { btn ->
            btn.text = if (stretchFill) "16:10" else "4:3"
            btn.background = GradientDrawable().apply {
                cornerRadius = dp(10).toFloat()
                setColor(if (stretchFill) Color.parseColor("#8EE6AD") else Color.parseColor("#1C1C1F"))
                if (!stretchFill) setStroke(1, Color.parseColor("#22FFFFFF"))
            }
            btn.setTextColor(if (stretchFill) Color.parseColor("#0E331C") else Color.parseColor("#E8E8ED"))
        }
    }

    private fun toggleHudVisibility() {
        hudCollapsed = !hudCollapsed
        applyHudCollapsedState()
    }

    private fun applyHudCollapsedState() {
        leftRail?.visibility = if (hudCollapsed) View.GONE else View.VISIBLE
        rightRail?.visibility = if (hudCollapsed) View.GONE else View.VISIBLE
        hudRestorePill?.visibility = if (hudCollapsed) View.VISIBLE else View.GONE
        applyEffectiveStretchFill()
        fitSurfaceAboveKeyboard()
    }

    private fun applyEffectiveStretchFill() {
        val hudVisible = leftRail != null && !hudCollapsed
        val effectiveStretch = if (hudVisible) false else stretchFill
        try {
            ScummVM.setMSCUMMStretchFill(effectiveStretch)
        } catch (_: Throwable) {}
    }

    private fun makeHudButton(label: String, accent: Boolean = false, highlight: Boolean = false, danger: Boolean = false, onClick: () -> Unit): TextView {
        val bg = GradientDrawable().apply {
            cornerRadius = dp(10).toFloat()
            val fill = when {
                accent -> Color.parseColor("#86E39B")
                highlight -> Color.parseColor("#8EE6AD")
                danger -> Color.parseColor("#2C2C31")
                else -> Color.parseColor("#1C1C1F")
            }
            setColor(fill)
            if (!accent && !highlight) setStroke(1, Color.parseColor("#22FFFFFF"))
        }
        return TextView(this).apply {
            text = label
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 10.5f)
            setTextColor(
                when {
                    accent -> Color.parseColor("#0A3517")
                    highlight -> Color.parseColor("#0E331C")
                    danger -> Color.parseColor("#F79D9D")
                    else -> Color.parseColor("#E8E8ED")
                }
            )
            background = bg
            setPadding(dp(4), dp(10), dp(4), dp(10))
            setOnClickListener { onClick() }
        }
    }

    private fun hudBtnParams(): LinearLayout.LayoutParams =
        LinearLayout.LayoutParams(dp(58), dp(48)).apply {
            topMargin = dp(6)
            bottomMargin = dp(6)
        }

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, value.toFloat(), resources.displayMetrics).toInt()

    private fun toggleAzertyKeyboard() {
        vkbVisible = !vkbVisible
        if (azertyOverlay == null) {
            installAzertyKeyboard()
        }
        azertyOverlay?.visibility = if (vkbVisible) View.VISIBLE else View.GONE
        fitSurfaceAboveKeyboard()
    }

    /** Tiroir : le jeu rétrécit et le clavier se place dessous, entre les rails, sans rien recouvrir. */
    private fun fitSurfaceAboveKeyboard() {
        val panel = azertyOverlay ?: return
        val side = if (leftRail != null && !hudCollapsed) dp(72) else 0
        (panel.layoutParams as? ViewGroup.MarginLayoutParams)?.let {
            it.leftMargin = side
            it.rightMargin = side
            panel.layoutParams = it
        }
        panel.post {
            val surface = getMainSurfaceBridge() ?: return@post
            val params = surface.layoutParams as? ViewGroup.MarginLayoutParams ?: return@post
            params.bottomMargin = if (vkbVisible) panel.height else 0
            surface.layoutParams = params
        }
    }

    private fun installAzertyKeyboard() {
        val root = findViewById<ViewGroup>(android.R.id.content) ?: return
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(10), dp(8), dp(10), dp(10))
            setBackgroundColor(Color.parseColor("#1C1C1F"))
            isClickable = true
            isFocusable = false
        }

        fun makeKey(label: String, weight: Float = 1f, accent: Boolean = false, danger: Boolean = false, onTap: () -> Unit): TextView {
            val btn = TextView(this).apply {
                text = label
                gravity = Gravity.CENTER
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                setTextColor(
                    when {
                        accent -> Color.parseColor("#0A3517")
                        danger -> Color.parseColor("#F79D9D")
                        else -> Color.parseColor("#E8E8ED")
                    }
                )
                background = GradientDrawable().apply {
                    cornerRadius = dp(8).toFloat()
                    setColor(
                        when {
                            accent -> Color.parseColor("#86E39B")
                            danger -> Color.parseColor("#2C2C31")
                            else -> Color.parseColor("#232327")
                        }
                    )
                    if (!accent) setStroke(1, Color.parseColor("#22FFFFFF"))
                }
                setPadding(dp(4), 0, dp(4), 0)
                setOnClickListener { onTap() }
            }
            return btn
        }

        fun addKeyRow(build: (LinearLayout) -> Unit) {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
            }
            build(row)
            panel.addView(row, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
                topMargin = dp(4)
            })
        }

        fun keyParams(weight: Float = 1f): LinearLayout.LayoutParams =
            LinearLayout.LayoutParams(0, dp(34), weight).apply {
                marginStart = dp(3)
                marginEnd = dp(3)
            }

        fun sendChar(ch: Char, keyCode: Int) {
            val outChar = if (shiftActive && ch.isLetter()) ch.uppercaseChar() else ch
            val meta = if (shiftActive) KeyEvent.META_SHIFT_ON else 0
            stylusController?.sendKeyTap(keyCode, outChar.code, meta)
            if (shiftActive) {
                shiftActive = false
                refreshShiftUi()
            }
        }

        fun charKeyCode(ch: Char): Int = when (ch.lowercaseChar()) {
            'a' -> KeyEvent.KEYCODE_A; 'b' -> KeyEvent.KEYCODE_B; 'c' -> KeyEvent.KEYCODE_C
            'd' -> KeyEvent.KEYCODE_D; 'e' -> KeyEvent.KEYCODE_E; 'f' -> KeyEvent.KEYCODE_F
            'g' -> KeyEvent.KEYCODE_G; 'h' -> KeyEvent.KEYCODE_H; 'i' -> KeyEvent.KEYCODE_I
            'j' -> KeyEvent.KEYCODE_J; 'k' -> KeyEvent.KEYCODE_K; 'l' -> KeyEvent.KEYCODE_L
            'm' -> KeyEvent.KEYCODE_M; 'n' -> KeyEvent.KEYCODE_N; 'o' -> KeyEvent.KEYCODE_O
            'p' -> KeyEvent.KEYCODE_P; 'q' -> KeyEvent.KEYCODE_Q; 'r' -> KeyEvent.KEYCODE_R
            's' -> KeyEvent.KEYCODE_S; 't' -> KeyEvent.KEYCODE_T; 'u' -> KeyEvent.KEYCODE_U
            'v' -> KeyEvent.KEYCODE_V; 'w' -> KeyEvent.KEYCODE_W; 'x' -> KeyEvent.KEYCODE_X
            'y' -> KeyEvent.KEYCODE_Y; 'z' -> KeyEvent.KEYCODE_Z
            '0' -> KeyEvent.KEYCODE_0; '1' -> KeyEvent.KEYCODE_1; '2' -> KeyEvent.KEYCODE_2
            '3' -> KeyEvent.KEYCODE_3; '4' -> KeyEvent.KEYCODE_4; '5' -> KeyEvent.KEYCODE_5
            '6' -> KeyEvent.KEYCODE_6; '7' -> KeyEvent.KEYCODE_7; '8' -> KeyEvent.KEYCODE_8
            '9' -> KeyEvent.KEYCODE_9
            ',' -> KeyEvent.KEYCODE_COMMA
            '.' -> KeyEvent.KEYCODE_PERIOD
            '-' -> KeyEvent.KEYCODE_MINUS
            '/' -> KeyEvent.KEYCODE_SLASH
            '\'' -> KeyEvent.KEYCODE_APOSTROPHE
            else -> KeyEvent.KEYCODE_UNKNOWN
        }

        // Ligne 0 : Échap, F1..F8, flèches, Fermer
        addKeyRow { row ->
            row.addView(makeKey("Esc") { stylusController?.sendKeyTap(KeyEvent.KEYCODE_ESCAPE) }, keyParams(1.1f))
            val fnCodes = listOf(
                "F1" to KeyEvent.KEYCODE_F1, "F2" to KeyEvent.KEYCODE_F2,
                "F3" to KeyEvent.KEYCODE_F3, "F4" to KeyEvent.KEYCODE_F4,
                "F5" to KeyEvent.KEYCODE_F5, "F6" to KeyEvent.KEYCODE_F6,
                "F7" to KeyEvent.KEYCODE_F7, "F8" to KeyEvent.KEYCODE_F8
            )
            for ((lbl, code) in fnCodes) {
                row.addView(makeKey(lbl) { stylusController?.sendKeyTap(code) }, keyParams(0.9f))
            }
            row.addView(makeKey("◀") { stylusController?.sendKeyTap(KeyEvent.KEYCODE_DPAD_LEFT) }, keyParams(0.9f))
            row.addView(makeKey("▲") { stylusController?.sendKeyTap(KeyEvent.KEYCODE_DPAD_UP) }, keyParams(0.9f))
            row.addView(makeKey("▼") { stylusController?.sendKeyTap(KeyEvent.KEYCODE_DPAD_DOWN) }, keyParams(0.9f))
            row.addView(makeKey("▶") { stylusController?.sendKeyTap(KeyEvent.KEYCODE_DPAD_RIGHT) }, keyParams(0.9f))
            row.addView(makeKey("✕", danger = true) { toggleAzertyKeyboard() }, keyParams(1.0f))
        }

        // Ligne 1 : Chiffres + Retour arrière
        addKeyRow { row ->
            for (ch in listOf('1', '2', '3', '4', '5', '6', '7', '8', '9', '0')) {
                row.addView(makeKey(ch.toString()) { sendChar(ch, charKeyCode(ch)) }, keyParams(1f))
            }
            row.addView(makeKey("⌫", weight = 1.5f) { stylusController?.sendKeyTap(KeyEvent.KEYCODE_DEL) }, keyParams(1.5f))
        }

        // Ligne 2 : A Z E R T Y U I O P
        addKeyRow { row ->
            for (ch in "azertyuiop") {
                val b = makeKey(ch.toString()) { sendChar(ch, charKeyCode(ch)) }
                azertyLetterButtons.add(b to ch)
                row.addView(b, keyParams(1f))
            }
        }

        // Ligne 3 : Q S D F G H J K L M
        addKeyRow { row ->
            for (ch in "qsdfghjklm") {
                val b = makeKey(ch.toString()) { sendChar(ch, charKeyCode(ch)) }
                azertyLetterButtons.add(b to ch)
                row.addView(b, keyParams(1f))
            }
        }

        // Ligne 4 : Shift, W X C V B N , ; : ! Entrée
        addKeyRow { row ->
            val sBtn = makeKey("⇧") {
                shiftActive = !shiftActive
                refreshShiftUi()
            }
            shiftKeyBtn = sBtn
            row.addView(sBtn, keyParams(1.3f))
            for (ch in "wxcvbn") {
                val b = makeKey(ch.toString()) { sendChar(ch, charKeyCode(ch)) }
                azertyLetterButtons.add(b to ch)
                row.addView(b, keyParams(1f))
            }
            for (ch in listOf(',', ';', ':', '!')) {
                row.addView(makeKey(ch.toString()) { sendChar(ch, charKeyCode(ch)) }, keyParams(0.85f))
            }
            row.addView(makeKey("⏎", accent = true) { stylusController?.sendKeyTap(KeyEvent.KEYCODE_ENTER) }, keyParams(1.6f))
        }

        // Ligne 5 : Tab, Espace, ponctuation & accents FR
        addKeyRow { row ->
            row.addView(makeKey("Tab") { stylusController?.sendKeyTap(KeyEvent.KEYCODE_TAB) }, keyParams(1.1f))
            for (ch in listOf('\'', '-', '_')) {
                row.addView(makeKey(ch.toString()) { sendChar(ch, charKeyCode(ch)) }, keyParams(0.8f))
            }
            row.addView(makeKey("Espace") { sendChar(' ', KeyEvent.KEYCODE_SPACE) }, keyParams(4.5f))
            for (ch in listOf('.', '?', 'é', 'è', 'à', 'ç')) {
                row.addView(makeKey(ch.toString()) { sendChar(ch, charKeyCode(ch)) }, keyParams(0.8f))
            }
        }

        val lp = FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.BOTTOM)
        panel.visibility = View.GONE
        root.addView(panel, lp)
        azertyOverlay = panel
    }

    private fun refreshShiftUi() {
        shiftKeyBtn?.let { btn ->
            btn.background = GradientDrawable().apply {
                cornerRadius = dp(8).toFloat()
                setColor(Color.parseColor(if (shiftActive) "#86E39B" else "#232327"))
                if (!shiftActive) setStroke(1, Color.parseColor("#22FFFFFF"))
            }
            btn.setTextColor(Color.parseColor(if (shiftActive) "#0A3517" else "#E8E8ED"))
        }
        for ((btn, ch) in azertyLetterButtons) {
            btn.text = if (shiftActive) ch.uppercaseChar().toString() else ch.toString()
        }
    }
}
