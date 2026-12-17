package fr.stephan.mscumm.input

import android.os.SystemClock
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import fr.stephan.mscumm.data.HuionPrefs
import fr.stephan.mscumm.data.StylusSideAction
import org.scummvm.scummvm.ScummVM
import org.scummvm.scummvm.ScummVMEvents

/**
 * Contrôleur d'entrée dédié au stylet Huion PW510 (PenTech 3.0) sur la tablette Huion Note E :
 * - Survol (`ACTION_HOVER_MOVE` + `TOOL_TYPE_STYLUS`) : déplace le curseur sans cliquer.
 * - Pointe posée : clic gauche précis, ou clic droit / Menu F5 / Pause si le bouton latéral est enfoncé.
 * - Rejet de paume actif : ignore tout contact doigt pendant le survol et 350 ms après la levée du stylet.
 */
class StylusInputController(
    private val scummvm: ScummVM,
    private val fallbackEvents: ScummVMEvents,
    private val prefs: HuionPrefs,
    onStylusActiveChangedRaw: (Boolean) -> Unit,
    private val onCursorHiddenChanged: (Boolean) -> Unit = {}
) : View.OnHoverListener, View.OnTouchListener {

    private var stylusActiveSent: Boolean? = null
    // Le rappel n'est appelé qu'au changement d'état (le stylet envoie 200 à 360 événements par seconde).
    private val onStylusActiveChanged: (Boolean) -> Unit = { on ->
        if (stylusActiveSent != on) {
            stylusActiveSent = on
            onStylusActiveChangedRaw(on)
        }
    }

    /** À appeler quand l'écran se met en pause : plus de survol ni de bouton resté enfoncé. */
    fun reset() {
        stylusHovering = false
        if (leftDown) { leftDown = false; scummvm.pushEvent(ScummVMEvents.JE_LMB_UP, 0, 0, 0, 0, 0, 0) }
        if (rightDown) { rightDown = false; scummvm.pushEvent(ScummVMEvents.JE_RMB_UP, 0, 0, 0, 0, 0, 0) }
        onStylusActiveChanged(false)
    }

    private var stylusHovering = false
    private var lastStylusTimeMs = 0L
    private var leftDown = false
    private var rightDown = false
    private var cursorHidden = false

    // Toucher direct au doigt (1:1 sans avoir à attraper le curseur)
    private var fingerDownX = 0f
    private var fingerDownY = 0f
    private var fingerDownTimeMs = 0L
    private var fingerMoved = false
    private var fingerRightClicked = false
    private var fingerTwoFingerTap = false

    private fun setCursorHidden(hidden: Boolean) {
        if (cursorHidden == hidden) return
        cursorHidden = hidden
        try {
            ScummVM.setMSCUMMCursorHidden(hidden)
        } catch (_: Throwable) {}
        onCursorHiddenChanged(hidden)
    }

    companion object {
        private const val PALM_GRACE_MS = 350L
        private const val FINGER_TAP_SLOP_PX = 22f
        private const val FINGER_LONG_PRESS_MS = 450L
    }

    private fun isStylus(e: MotionEvent): Boolean {
        val tool = e.getToolType(0)
        return tool == MotionEvent.TOOL_TYPE_STYLUS || tool == MotionEvent.TOOL_TYPE_ERASER
    }

    private fun isSideButtonPressed(e: MotionEvent): Boolean {
        val state = e.buttonState
        return (state and MotionEvent.BUTTON_STYLUS_PRIMARY) != 0 ||
            (state and MotionEvent.BUTTON_STYLUS_SECONDARY) != 0 ||
            (state and MotionEvent.BUTTON_SECONDARY) != 0
    }

    override fun onHover(v: View, e: MotionEvent): Boolean {
        if (!isStylus(e)) return false
        lastStylusTimeMs = SystemClock.uptimeMillis()

        when (e.actionMasked) {
            MotionEvent.ACTION_HOVER_ENTER -> {
                stylusHovering = true
                onStylusActiveChanged(true)
                setCursorHidden(true)
            }
            MotionEvent.ACTION_HOVER_MOVE -> {
                setCursorHidden(true)
            }
            MotionEvent.ACTION_HOVER_EXIT -> {
                stylusHovering = false
                lastStylusTimeMs = SystemClock.uptimeMillis()
                onStylusActiveChanged(false)
            }
        }

        if (!prefs.stylusHover) return true

        val x = e.x.toInt()
        val y = e.y.toInt()
        scummvm.pushEvent(ScummVMEvents.JE_MOUSE_MOVE, x, y, 0, 0, 0, 0)
        return true
    }

    override fun onTouch(v: View, e: MotionEvent): Boolean {
        val now = SystemClock.uptimeMillis()

        if (isStylus(e)) {
            lastStylusTimeMs = now
            onStylusActiveChanged(true)
            setCursorHidden(true)
            return handleStylusTouch(e)
        }

        // Rejet de paume : bloque les contacts doigt/paume pendant l'usage du stylet
        if (prefs.palmRejection && (stylusHovering || (now - lastStylusTimeMs) < PALM_GRACE_MS)) {
            return true
        }

        setCursorHidden(false)
        if (!prefs.touchFallback) {
            return true
        }

        return handleDirectFingerTouch(e)
    }

    private fun handleDirectFingerTouch(e: MotionEvent): Boolean {
        val x = e.x.toInt()
        val y = e.y.toInt()
        val now = SystemClock.uptimeMillis()

        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                fingerDownX = e.x
                fingerDownY = e.y
                fingerDownTimeMs = now
                fingerMoved = false
                fingerRightClicked = false
                fingerTwoFingerTap = false
                scummvm.pushEvent(ScummVMEvents.JE_MOUSE_MOVE, x, y, 0, 0, 0, 0)
            }
            MotionEvent.ACTION_POINTER_DOWN -> {
                if (e.pointerCount == 2 && !fingerMoved && !fingerRightClicked) {
                    fingerTwoFingerTap = true
                }
            }
            MotionEvent.ACTION_MOVE -> {
                val dx = e.x - fingerDownX
                val dy = e.y - fingerDownY
                if (dx * dx + dy * dy > FINGER_TAP_SLOP_PX * FINGER_TAP_SLOP_PX) {
                    fingerMoved = true
                }
                scummvm.pushEvent(ScummVMEvents.JE_MOUSE_MOVE, x, y, 0, 0, 0, 0)
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                scummvm.pushEvent(ScummVMEvents.JE_MOUSE_MOVE, x, y, 0, 0, 0, 0)
                if (e.actionMasked == MotionEvent.ACTION_UP && !fingerMoved) {
                    val isRight = fingerTwoFingerTap || (now - fingerDownTimeMs) >= FINGER_LONG_PRESS_MS
                    if (isRight) {
                        scummvm.pushEvent(ScummVMEvents.JE_RMB_DOWN, x, y, 0, 0, 0, 0)
                        scummvm.pushEvent(ScummVMEvents.JE_RMB_UP, x, y, 0, 0, 0, 0)
                    } else {
                        scummvm.pushEvent(ScummVMEvents.JE_LMB_DOWN, x, y, 0, 0, 0, 0)
                        scummvm.pushEvent(ScummVMEvents.JE_LMB_UP, x, y, 0, 0, 0, 0)
                    }
                }
                fingerMoved = false
                fingerRightClicked = false
                fingerTwoFingerTap = false
            }
        }
        return true
    }

    private fun handleStylusTouch(e: MotionEvent): Boolean {
        val x = e.x.toInt()
        val y = e.y.toInt()

        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                scummvm.pushEvent(ScummVMEvents.JE_MOUSE_MOVE, x, y, 0, 0, 0, 0)
                // Le stylet Huion n'a pas de bouton latéral : son extrémité gomme joue ce rôle
                // (les stylets à bouton latéral restent pris en charge).
                if (e.getToolType(0) == MotionEvent.TOOL_TYPE_ERASER || isSideButtonPressed(e)) {
                    when (prefs.stylusSideAction) {
                        StylusSideAction.RIGHT_CLICK -> {
                            rightDown = true
                            scummvm.pushEvent(ScummVMEvents.JE_RMB_DOWN, x, y, 0, 0, 0, 0)
                        }
                        StylusSideAction.MENU_F5 -> scummvm.pushEvent(ScummVMEvents.JE_MENU, 0, 0, 0, 0, 0, 0)
                        StylusSideAction.PAUSE -> sendKeyTap(KeyEvent.KEYCODE_SPACE)
                    }
                } else {
                    leftDown = true
                    scummvm.pushEvent(ScummVMEvents.JE_LMB_DOWN, x, y, 0, 0, 0, 0)
                }
            }
            MotionEvent.ACTION_MOVE -> {
                scummvm.pushEvent(ScummVMEvents.JE_MOUSE_MOVE, x, y, 0, 0, 0, 0)
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                scummvm.pushEvent(ScummVMEvents.JE_MOUSE_MOVE, x, y, 0, 0, 0, 0)
                if (leftDown) {
                    leftDown = false
                    scummvm.pushEvent(ScummVMEvents.JE_LMB_UP, x, y, 0, 0, 0, 0)
                }
                if (rightDown) {
                    rightDown = false
                    scummvm.pushEvent(ScummVMEvents.JE_RMB_UP, x, y, 0, 0, 0, 0)
                }
            }
        }
        return true
    }

    fun sendKeyTap(keyCode: Int, unicodeChar: Int = 0, metaState: Int = 0) {
        scummvm.pushEvent(ScummVMEvents.JE_SYS_KEY, KeyEvent.ACTION_DOWN, keyCode, unicodeChar, metaState, 0, 0)
        scummvm.pushEvent(ScummVMEvents.JE_SYS_KEY, KeyEvent.ACTION_UP, keyCode, unicodeChar, metaState, 0, 0)
    }
}
