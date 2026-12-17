/* mSCUMM — rembobinage anti-impasse : sauvegardes tournantes dans les emplacements 88 à 99. */

#include "common/algorithm.h"
#include "common/config-manager.h"
#include "common/ptr.h"
#include "common/savefile.h"
#include "common/system.h"
#include "common/ustr.h"
#include "engines/engine.h"
#include "engines/metaengine.h"
#include "engines/savestate.h"
#include "graphics/surface.h"
#include "graphics/thumbnail.h"
#include "image/bmp.h"

#include "gui/dialog.h"
#include "gui/gui-manager.h"
#include "gui/mscumm-rewind.h"
#include "gui/widget.h"

namespace GUI {

namespace {

enum { kFirstSlot = 88, kSlots = 12, kLoad = 'mRew' };
const uint32 kMinDelay = 30000; // entre deux points de retour
const uint32 kSettle = 2000;    // le temps que la salle soit affichée

struct Point {
	int slot, room;
	uint sequence;
	SaveStateDescriptor save;
};

bool newest(const Point &a, const Point &b) {
	return a.sequence > b.sequence;
}

// Points de retour existants, du plus récent au plus ancien.
Common::Array<Point> points() {
	Common::Array<Point> found;
	const MetaEngine *meta = g_engine->getMetaEngine();
	const Common::String target = ConfMan.getActiveDomainName();
	for (int slot = kFirstSlot; slot < kFirstSlot + kSlots; ++slot) {
		Point point;
		point.slot = slot;
		point.save = meta->querySaveMetaInfos(target.c_str(), slot);
		const Common::String name = point.save.getDescription();
		if (sscanf(name.c_str(), "Retour %u salle %d", &point.sequence, &point.room) == 2)
			found.push_back(point);
	}
	Common::sort(found.begin(), found.end(), newest);
	return found;
}

void save(int room) {
	const Common::Array<Point> existing = points();
	int slot = -1;
	for (int candidate = kFirstSlot; candidate < kFirstSlot + kSlots && slot < 0; ++candidate) {
		bool used = false;
		for (const Point &point : existing)
			used |= point.slot == candidate;
		// Un emplacement occupé par une sauvegarde du joueur n'est jamais touché.
		const Common::String owner = g_engine->getMetaEngine()->querySaveMetaInfos(
		    ConfMan.getActiveDomainName().c_str(), candidate).getDescription();
		if (!used && owner.empty())
			slot = candidate;
	}
	if (slot < 0) {
		if (existing.empty())
			return;
		slot = existing.back().slot; // le plus ancien
	}
	const uint sequence = existing.empty() ? 1 : existing.front().sequence + 1;

	// Le moteur attend d'être en pause, comme depuis son menu.
	PauseToken pause = g_engine->pauseEngine();
	const Common::Error saveError = g_engine->saveGameState(slot, Common::String::format("Retour %u salle %d", sequence, room));
	if (saveError.getCode() != Common::kNoError)
		return; // disque plein ou écriture refusée : pas de vignette orpheline

	// « Où j'en étais ? » : une image de la salle, lue par l'appli à côté des sauvegardes.
	Graphics::Surface view;
	if (Graphics::createThumbnail(view)) {
		const Common::String name = Common::String::format("%s.vue%d.bmp", ConfMan.getActiveDomainName().c_str(), slot);
		Common::ScopedPtr<Common::OutSaveFile> file(g_system->getSavefileManager()->openForSaving(name, false));
		if (file) {
			Image::writeBMP(*file, view);
			file->finalize();
		}
		view.free();
	}
}

class MSCUMMRewind : public Dialog {
public:
	explicit MSCUMMRewind(const Common::Array<Point> &found);
	void handleCommand(CommandSender *sender, uint32 cmd, uint32 data) override;
	void open() override;
	int _chosen = -1;

private:
	const Common::Array<Point> &_found;
	Common::Array<PicButtonWidget *> _buttons;
	int _thumbW, _thumbH;
};

MSCUMMRewind::MSCUMMRewind(const Common::Array<Point> &found) : Dialog(0, 0, 10, 10), _found(found) {
	const int screenW = g_system->getOverlayWidth(), screenH = g_system->getOverlayHeight();
	const int scale = MAX<int>(1, (int)(g_gui.getScaleFactor() + 0.5f));
	const int margin = 12 * scale, line = 18 * scale;
	const int thumbW = MIN<int>(160 * scale, (screenW - 6 * margin) / 4);
	const int thumbH = thumbW * 3 / 4;
	_thumbW = thumbW;
	_thumbH = thumbH;
	const Common::String lang = ConfMan.hasKey("mscumm_ui_lang") ? ConfMan.get("mscumm_ui_lang") : "fr";
	const bool fr = lang == "fr";
	const char *title = fr ? "Revenir en arrière" : lang == "es" ? "Volver atrás" : lang == "it" ? "Torna indietro" : "Rewind";
	const char *none = fr ? "Aucun point de retour pour l'instant." : lang == "es" ? "Todavía no hay puntos de retorno." :
	                   lang == "it" ? "Ancora nessun punto di ritorno." : "No rewind point yet.";

	_w = 4 * thumbW + 5 * margin;
	int y = margin;
	new StaticTextWidget(this, margin, y, _w - 2 * margin, line, Common::U32String(title, Common::kUtf8), Graphics::kTextAlignCenter);
	y += line + margin;
	if (found.empty()) {
		new StaticTextWidget(this, margin, y, _w - 2 * margin, line, Common::U32String(none, Common::kUtf8), Graphics::kTextAlignCenter);
		y += line + margin;
	}
	for (uint i = 0; i < found.size(); ++i) {
		const int x = margin + (i % 4) * (thumbW + margin);
		const int top = y + (i / 4) * (thumbH + line + margin);
		PicButtonWidget *button = new PicButtonWidget(this, x, top, thumbW, thumbH, Common::U32String(), kLoad + i);
		_buttons.push_back(button);
		new StaticTextWidget(this, x, top + thumbH, thumbW, line,
		                     Common::U32String(found[i].save.getSaveTime()), Graphics::kTextAlignCenter);
	}
	y += (int)((found.size() + 3) / 4) * (thumbH + line + margin);
	new ButtonWidget(this, _w / 2 - 55 * scale, y, 110 * scale, 24 * scale,
	                 Common::U32String(fr ? "Fermer" : "Close"), Common::U32String(), kCloseCmd);
	_h = y + 24 * scale + margin;
	_x = (screenW - _w) / 2;
	_y = (screenH - _h) / 2;
}

// Les images ne sont acceptées qu'une fois la fenêtre visible.
void MSCUMMRewind::open() {
	Dialog::open();
	for (uint i = 0; i < _buttons.size(); ++i) {
		const Graphics::Surface *thumbnail = _found[i].save.getThumbnail();
		if (!thumbnail)
			continue;
		Graphics::Surface *fitted = thumbnail->scale(_thumbW, _thumbH, true);
		_buttons[i]->setGfx(fitted, kPicButtonStateEnabled, false);
		_buttons[i]->setGfx(fitted, kPicButtonHighlight, false);
		_buttons[i]->setGfx(fitted, kPicButtonStatePressed, false);
		fitted->free();
		delete fitted;
	}
}

void MSCUMMRewind::handleCommand(CommandSender *sender, uint32 cmd, uint32 data) {
	if (cmd >= kLoad && cmd < kLoad + kSlots) {
		_chosen = cmd - kLoad;
		close();
	} else {
		Dialog::handleCommand(sender, cmd, data);
	}
}

} // End of anonymous namespace

void mscummRewindTick(int room) {
	static int savedRoom = -1, seenRoom = -1;
	static uint32 changed = 0, saved = 0;
	if (!g_engine || g_engine->isPaused())
		return;
	// ScummVM interdit par défaut cette sauvegarde dans les jeux Sierra ; elle reste limitée
	// aux moments où le joueur a la main (canSaveGameStateCurrently).
	static bool allowed = false;
	if (!allowed) {
		ConfMan.setBool("gmm_save_enabled", true, Common::ConfigManager::kTransientDomain);
		allowed = true;
	}
	const uint32 now = g_system->getMillis();
	if (room != seenRoom) {
		seenRoom = room;
		changed = now;
	}
	if (room == savedRoom || now - changed < kSettle || (saved && now - saved < kMinDelay) ||
	    !g_engine->canSaveGameStateCurrently())
		return;
	savedRoom = room;
	saved = now;
	save(room);
}

void runMSCUMMRewind() {
	if (!g_engine || g_engine->isPaused())
		return;
	const Common::Array<Point> found = points();
	int chosen;
	{
		PauseToken pause = g_engine->pauseEngine();
		MSCUMMRewind dialog(found);
		dialog.runModal();
		chosen = dialog._chosen;
	}
	if (chosen >= 0 && g_engine->canLoadGameStateCurrently())
		g_engine->loadGameState(found[chosen].slot);
}

} // End of namespace GUI
