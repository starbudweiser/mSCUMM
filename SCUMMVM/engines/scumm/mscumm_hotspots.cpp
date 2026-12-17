/* mSCUMM — révélateur d'objets cliquables (GPL-3.0, comme ScummVM). */

#include "common/system.h"
#include "gui/dialog.h"
#include "gui/gui-manager.h"
#include "gui/widget.h"
#include "graphics/font.h"
#include "graphics/managed_surface.h"

#include "scumm/actor.h"
#include "scumm/object.h"
#include "scumm/scumm.h"

#if defined(USE_OPENGL)
#include "backends/graphics/opengl/opengl-graphics.h"
#endif

namespace Scumm {

namespace {

struct Hotspot {
	float x, y; // position dans l'image du jeu, de 0 à 1
	Common::U32String name;
};

// Point bleu cerclé de blanc, à l'emplacement exact de l'objet.
Common::SharedPtr<Graphics::ManagedSurface> makeDot(int d) {
	const Graphics::PixelFormat format = g_gui.theme()->getPixelFormat();
	const Graphics::PixelFormat argb(4, 8, 8, 8, 8, 16, 8, 0, 24);
	Graphics::ManagedSurface dot(d, d, argb);
	const float r = d / 2.0f;
	for (int y = 0; y < d; ++y) {
		for (int x = 0; x < d; ++x) {
			const float dx = x + 0.5f - r, dy = y + 0.5f - r;
			const float dist = sqrtf(dx * dx + dy * dy);
			uint32 color = argb.ARGBToColor(0, 0, 0, 0);
			if (dist <= r * 0.68f)
				color = argb.ARGBToColor(255, 0x84, 0xc2, 0xff);
			else if (dist <= r)
				color = argb.ARGBToColor(255, 255, 255, 255);
			dot.setPixel(x, y, color);
		}
	}
	Common::SharedPtr<Graphics::ManagedSurface> out(new Graphics::ManagedSurface());
	out->copyFrom(dot);
	if (format.aBits() > 0)
		out->convertToInPlace(format);
	return out;
}

// Affiche un nom par objet ; se ferme au clic, à la touche ou après 3 secondes.
class HotspotDialog : public GUI::Dialog {
public:
	HotspotDialog(const Common::Array<Hotspot> &spots)
		: GUI::Dialog(0, 0, g_system->getOverlayWidth(), g_system->getOverlayHeight()), _openedAt(0) {
		_backgroundType = GUI::ThemeEngine::kDialogBackgroundNone;

		float left = 0.0f, top = 0.0f, width = 1.0f, height = 1.0f;
#if defined(USE_OPENGL)
		OpenGL::OpenGLGraphicsManager::getMSCUMMGameRect(left, top, width, height);
#endif
		const int screenW = g_system->getOverlayWidth();
		const int screenH = g_system->getOverlayHeight();
		const Graphics::Font &font = g_gui.getFont();
		const int h = font.getFontHeight() * 8 / 5;
		Common::Array<Common::Rect> placed;

		for (uint i = 0; i < spots.size(); ++i) {
			const int w = font.getStringWidth(spots[i].name) + h;
			const int px = (int)((left + spots[i].x * width) * screenW);
			const int py = (int)((top + spots[i].y * height) * screenH);
			const int d = h / 2;
			GUI::GraphicsWidget *dot = new GUI::GraphicsWidget(this, px - d / 2, py - d / 2, d, d, false);
			Common::SharedPtr<Graphics::ManagedSurface> gfx = makeDot(d);
			dot->setGfx(gfx);
			// Le nom se place sous le point.
			int x = px - w / 2;
			int y = py + d / 2 + 2;
			x = CLIP<int>(x, 0, MAX(0, screenW - w));
			// Deux noms superposés : le second descend.
			Common::Rect r(x, y, x + w, y + h);
			for (uint tries = 0; tries < placed.size(); ++tries) {
				bool moved = false;
				for (uint j = 0; j < placed.size(); ++j) {
					if (r.intersects(placed[j])) {
						r.moveTo(r.left, placed[j].bottom + 2);
						moved = true;
					}
				}
				if (!moved)
					break;
			}
			placed.push_back(r);
			new GUI::ButtonWidget(this, r.left, CLIP<int>(r.top, 0, MAX(0, screenH - h)), w, h, false,
			                      spots[i].name, Common::U32String(), kCloseCmd);
		}
	}

	void open() override {
		GUI::Dialog::open();
		_openedAt = g_system->getMillis();
	}

	void handleTickle() override {
		if (g_system->getMillis() - _openedAt > 3000)
			close();
	}

	void handleCommand(GUI::CommandSender *sender, uint32 cmd, uint32 data) override { close(); }
	void handleMouseDown(int x, int y, int button, int clickCount) override { close(); }
	void handleKeyDown(Common::KeyState state) override { close(); }
	// La mise en page ne suit pas un redimensionnement : on ferme.
	void reflowLayout() override {}

private:
	enum { kCloseCmd = 'MHCL' };
	uint32 _openedAt;
};

} // End of anonymous namespace

void ScummEngine::showMSCUMMHotspots() {
	if (_screenWidth <= 0 || _screenHeight <= 0)
		return;

	const int camX = _virtscr[kMainVirtScreen].xstart;
	const int camY = _virtscr[kMainVirtScreen].topline;
	const int viewH = _virtscr[kMainVirtScreen].h;
	const int mask = (_game.version <= 2) ? kObjectStateIntrinsic : 0xF;
	const Common::CodePage page = (_language == Common::EN_ANY || _language == Common::FR_FRA ||
	                               _language == Common::DE_DEU || _language == Common::ES_ESP ||
	                               _language == Common::IT_ITA) ? Common::kDos850 : Common::kWindows1252;
	Common::Array<Hotspot> spots;

	auto add = [&](const byte *raw, int x, int y) {
		if (!raw || x < 0 || x >= _screenWidth || y < 0 || y >= viewH)
			return;
		byte text[512];
		convertMessageToString(raw, text, sizeof(text));
		Common::String name;
		for (const byte *p = text; *p; ++p)
			if (*p >= ' ' && *p != '@' && *p != '^')
				name += (char)*p;
		name.trim();
		if (name.empty())
			return;
		Hotspot spot;
		spot.x = (float)x / _screenWidth;
		spot.y = (float)(y + camY) / _screenHeight;
		spot.name = !isMSCUMMTranslated() ? Common::U32String(name, page) : mscummDecode(name);
		spots.push_back(spot);
	};

	// Mêmes règles que findObject() : objet touchable et parent dans le bon état.
	for (int i = 1; i < _numLocalObjects; i++) {
		const ObjectData &od = _objs[i];
		if (od.obj_nr < 1 || getClass(od.obj_nr, kObjectClassUntouchable))
			continue;
		if (_game.version > 0 && _game.version <= 2 && (od.state & kObjectStateUntouchable))
			continue;
		int b = i;
		bool visible = false;
		int guard = 0;
		do {
			if (++guard > _numLocalObjects + 1)
				break; // données cycliques : l'objet est ignoré
			const byte a = _objs[b].parentstate;
			b = _objs[b].parent;
			if (b == 0) {
				visible = true;
				break;
			}
			if ((_objs[b].state & mask) != a)
				break;
		} while (true);
		if (visible)
			add(getObjOrActorName(od.obj_nr), od.x_pos + od.width / 2 - camX, od.y_pos + od.height / 2);
	}

	const int ego = (VAR_EGO != 0xFF) ? VAR(VAR_EGO) : 0;
	for (int i = 1; i < _numActors; i++) {
		Actor *a = _actors[i];
		if (i == ego || !a->isInCurrentRoom() || !a->_visible || getClass(i, kObjectClassUntouchable))
			continue;
		add(a->getActorName(), a->getPos().x - camX, a->getPos().y - 30);
	}

	if (spots.empty())
		return;
	HotspotDialog dialog(spots);
	runDialog(dialog);
}

} // End of namespace Scumm
