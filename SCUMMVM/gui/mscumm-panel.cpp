/* mSCUMM — panneau des réglages en cours de partie (GPL-3.0). */

#include "common/config-manager.h"
#include "common/system.h"
#include "common/ustr.h"
#include "engines/engine.h"
#include "graphics/scalerplugin.h"

#include "gui/dialog.h"
#include "gui/gui-manager.h"
#include "gui/mscumm-panel.h"
#include "gui/mscumm-rewind.h"
#include "gui/widget.h"
#include "gui/widgets/popup.h"

#if defined(USE_OPENGL) && !USE_FORCED_GLES
#include "backends/graphics/opengl/opengl-graphics.h"
#endif

namespace GUI {

namespace {

enum {
	kRender = 'mRnd', kScaler = 'mScl', kShader = 'mShd', kFilter = 'mFlt',
	kAspect = 'mAsp', kScreen = 'mFsc', kFullMenu = 'mGmm', kRewind = 'mRwd'
};

// Textes : fr, en, es, it (langue envoyée par l'appli).
const char *const kTexts[][4] = {
	{"Réglages en jeu", "In-game settings", "Ajustes en partida", "Impostazioni di gioco"},
	{"Rendu mSCUMM", "mSCUMM render", "Render mSCUMM", "Resa mSCUMM"},
	{"Scaler", "Scaler", "Escalador", "Scaler"},
	{"Shader", "Shader", "Shader", "Shader"},
	{"Lissage", "Smoothing", "Suavizado", "Filtro bilineare"},
	{"Format 4:3", "4:3 aspect", "Formato 4:3", "Formato 4:3"},
	{"Plein écran", "Full screen", "Pantalla completa", "Schermo intero"},
	{"Menu complet ScummVM", "Full ScummVM menu", "Menú completo de ScummVM", "Menu completo ScummVM"},
	{"Fermer", "Close", "Cerrar", "Chiudi"},
	{"Oui", "On", "Sí", "Sì"},
	{"Non", "Off", "No", "No"},
	{"Aucun", "None", "Ninguno", "Nessuno"},
	{"Classique", "Classic", "Clásico", "Classico"},
	{"Revenir en arrière", "Rewind", "Volver atrás", "Torna indietro"}
};
enum { tTitle, tRender, tScaler, tShader, tFilter, tAspect, tScreen, tFullMenu, tClose, tOn, tOff, tNone, tClassic, tRewind };

Common::U32String text(int id) {
	const Common::String lang = ConfMan.hasKey("mscumm_ui_lang") ? ConfMan.get("mscumm_ui_lang") : "fr";
	const int column = lang == "en" ? 1 : lang == "es" ? 2 : lang == "it" ? 3 : 0;
	return Common::U32String(kTexts[id][column], Common::kUtf8);
}

const char *const kShaders[][2] = {
	{"", ""}, {"xBRZ", "xbrz/xbrz-freescale.glslp"}, {"ScaleFX", "scalefx/scalefx.glslp"},
	{"CRT Lottes", "crt/crt-lottes.glslp"}, {"CRT Geom", "crt/crt-geom.glslp"},
	{"Cartoon", "cel/advcartoon.glslp"}
};

class MSCUMMPanel : public Dialog {
public:
	MSCUMMPanel();
	void handleCommand(CommandSender *sender, uint32 cmd, uint32 data) override;
	bool _openFullMenu = false, _openRewind = false;

private:
	PopUpWidget *row(int label, uint32 cmd);
	PopUpWidget *toggle(int label, uint32 cmd, bool on);
	int _scale, _y;
};

PopUpWidget *MSCUMMPanel::row(int label, uint32 cmd) {
	new StaticTextWidget(this, 20 * _scale, _y + 3 * _scale, 130 * _scale, 18 * _scale, text(label), Graphics::kTextAlignLeft);
	PopUpWidget *popup = new PopUpWidget(this, 160 * _scale, _y, 200 * _scale, 22 * _scale, Common::U32String(), cmd);
	_y += 30 * _scale;
	return popup;
}

PopUpWidget *MSCUMMPanel::toggle(int label, uint32 cmd, bool on) {
	PopUpWidget *popup = row(label, cmd);
	popup->appendEntry(text(tOff), 0);
	popup->appendEntry(text(tOn), 1);
	popup->setSelectedTag(on ? 1 : 0);
	return popup;
}

MSCUMMPanel::MSCUMMPanel() : Dialog(0, 0, 10, 10) {
	_scale = MAX<int>(1, (int)(g_gui.getScaleFactor() + 0.5f));
	_y = 16 * _scale;
	new StaticTextWidget(this, 20 * _scale, _y, 340 * _scale, 18 * _scale, text(tTitle), Graphics::kTextAlignCenter);
	_y += 32 * _scale;

#if defined(USE_OPENGL) && !USE_FORCED_GLES
	PopUpWidget *render = row(tRender, kRender);
	render->appendEntry(text(tClassic), 0);
	render->appendEntry(Common::U32String("Gouache HDR"), 1);
	render->appendEntry(Common::U32String("HD-2D"), 2);
	render->appendEntry(Common::U32String("Gouache + HD-2D"), 3);
	render->setSelectedTag(OpenGL::OpenGLGraphicsManager::getMSCUMMRenderModeLive());
#endif

	if (g_system->hasFeature(OSystem::kFeatureScalers)) {
		PopUpWidget *scaler = row(tScaler, kScaler);
		const PluginList &plugins = ScalerMan.getPlugins();
		for (uint i = 0; i < plugins.size(); ++i) {
			const ScalerPluginObject &object = plugins[i]->get<ScalerPluginObject>();
			for (uint factor : object.getFactors())
				scaler->appendEntry(Common::U32String(Common::String::format("%s %ux", object.getPrettyName(), factor)), i * 16 + factor);
		}
		scaler->setSelectedTag(g_system->getScaler() * 16 + g_system->getScaleFactor());
	}

	if (g_system->hasFeature(OSystem::kFeatureShaders)) {
		PopUpWidget *shader = row(tShader, kShader);
		const Common::String current = ConfMan.hasKey("shader") ? ConfMan.get("shader") : "";
		uint selected = 0;
		for (uint i = 0; i < ARRAYSIZE(kShaders); ++i) {
			shader->appendEntry(i ? Common::U32String(kShaders[i][0]) : text(tNone), i);
			if (i && current.hasSuffix(kShaders[i][1]))
				selected = i;
		}
		shader->setSelectedTag(selected);
	}

	toggle(tFilter, kFilter, g_system->getFeatureState(OSystem::kFeatureFilteringMode));
	toggle(tAspect, kAspect, g_system->getFeatureState(OSystem::kFeatureAspectRatioCorrection));
	toggle(tScreen, kScreen, g_system->getFeatureState(OSystem::kFeatureFullscreenMode));

	_y += 8 * _scale;
	if (ConfMan.get("engineid") == "sci" || ConfMan.get("engineid") == "scumm") {
		new ButtonWidget(this, 20 * _scale, _y, 340 * _scale, 24 * _scale, text(tRewind), Common::U32String(), kRewind);
		_y += 32 * _scale;
	}
	new ButtonWidget(this, 20 * _scale, _y, 220 * _scale, 24 * _scale, text(tFullMenu), Common::U32String(), kFullMenu);
	new ButtonWidget(this, 250 * _scale, _y, 110 * _scale, 24 * _scale, text(tClose), Common::U32String(), kCloseCmd);
	_w = 380 * _scale;
	_h = _y + 40 * _scale;
	_x = (g_system->getOverlayWidth() - _w) / 2;
	_y = (g_system->getOverlayHeight() - _h) / 2;
}

void MSCUMMPanel::handleCommand(CommandSender *sender, uint32 cmd, uint32 data) {
	switch (cmd) {
	case kRender:
#if defined(USE_OPENGL) && !USE_FORCED_GLES
		OpenGL::OpenGLGraphicsManager::setMSCUMMRenderModeLive(data);
#endif
		break;
	case kScaler:
	case kShader:
	case kFilter:
	case kAspect:
	case kScreen:
		g_system->beginGFXTransaction();
		if (cmd == kScaler) {
			g_system->setScaler(data / 16, data % 16);
		} else if (cmd == kShader) {
			ConfMan.set("shader", kShaders[data][1], Common::ConfigManager::kTransientDomain);
			g_system->setShader(Common::Path(kShaders[data][1], '/'));
		} else {
			g_system->setFeatureState(cmd == kFilter ? OSystem::kFeatureFilteringMode :
			                          cmd == kAspect ? OSystem::kFeatureAspectRatioCorrection :
			                          OSystem::kFeatureFullscreenMode, data != 0);
		}
		g_system->endGFXTransaction();
		g_gui.checkScreenChange();
		break;
	case kRewind:
		_openRewind = true;
		close();
		break;
	case kFullMenu:
		_openFullMenu = true;
		close();
		break;
	default:
		Dialog::handleCommand(sender, cmd, data);
	}
}

} // End of anonymous namespace

void runMSCUMMPanel() {
	if (!g_engine || g_engine->isPaused())
		return;
	bool fullMenu, rewind;
	{
		PauseToken pause = g_engine->pauseEngine();
		MSCUMMPanel panel;
		panel.runModal();
		fullMenu = panel._openFullMenu;
		rewind = panel._openRewind;
	}
	if (rewind)
		runMSCUMMRewind();
	else if (fullMenu)
		g_engine->openMainMenuDialog();
}

} // End of namespace GUI
