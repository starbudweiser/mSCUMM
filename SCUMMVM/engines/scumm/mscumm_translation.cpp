/* mSCUMM — traduction préparée : mscumm_fr.tsv dans le dossier du jeu (GPL-3.0). */

#include "common/file.h"
#include "common/tokenizer.h"
#include "common/ustr.h"

#include "scumm/scumm.h"

namespace Scumm {

namespace {

// La police française des jeux V1/V2 place ses accents sur des signes ASCII.
struct Accent {
	uint32 unicode;
	const char *code;
};

const Accent kAccents[] = {
	{0xE0, "<"}, {0xE2, "="}, {0xE7, ">"}, {0xE9, "["}, {0xE8, "\\"}, {0xEA, "]"}, {0xEF, "_"},
	{0xEE, "{"}, {0xF4, "|"}, {0xF9, "}"}, {0xFB, "~"}, {0xEB, "]"}, {0xC0, "A"}, {0xC2, "A"},
	{0xC7, "C"}, {0xC9, "E"}, {0xC8, "E"}, {0xCA, "E"}, {0xCE, "I"}, {0xD4, "O"}, {0x153, "oe"},
	{0x152, "Oe"}, {0xAB, "\""}, {0xBB, "\""}, {0xA0, " "}, {0x202F, " "}
};

// « \001 » (ligne) et « \003 » (page) deviennent les codes du moteur.
Common::String encode(const Common::String &utf8) {
	const Common::U32String text = utf8.decode(Common::kUtf8);
	Common::String out;
	for (uint i = 0; i < text.size(); ++i) {
		const uint32 c = text[i];
		if (c == '\\' && i + 3 < text.size() && text[i + 1] == '0' && text[i + 2] == '0') {
			out += (char)0xFF;
			out += (char)(text[i + 3] - '0');
			i += 3;
		} else if (c < 0x80) {
			out += (char)c;
		} else {
			for (const Accent &a : kAccents) {
				if (a.unicode == c) {
					out += a.code;
					break;
				}
			}
		}
	}
	return out;
}

} // End of anonymous namespace

void ScummEngine::loadMSCUMMTranslation() {
	_mscummTranslation.clear();
	if (_game.version > 2 || (_language != Common::EN_ANY && _language != Common::UNK_LANG))
		return;

	Common::File file;
	if (!file.open("mscumm_fr.tsv"))
		return;

	while (!file.eos()) {
		const Common::String line = file.readLine();
		const size_t tab = line.findFirstOf('\t');
		if (tab == Common::String::npos)
			continue;
		_mscummTranslation[Common::String(line.c_str(), tab)] = encode(Common::String(line.c_str() + tab + 1));
	}
}

const byte *ScummEngine::mscummTranslate(const byte *msg) {
	if (!msg || _mscummTranslation.empty())
		return msg;

	Common::String key;
	for (const byte *p = msg; *p; ++p) {
		if (*p == 0xFF) {
			// Seuls les sauts de ligne et de page sont traduits.
			const byte code = p[1];
			if (code != 1 && code != 3)
				return msg;
			key += Common::String::format("\\%03d", code);
			++p;
		} else if (*p != '@') {
			key += (char)*p;
		}
	}
	while (key.lastChar() == ' ')
		key.deleteLastChar();

	Common::StringMap::const_iterator it = _mscummTranslation.find(key);
	return it == _mscummTranslation.end() ? msg : (const byte *)it->_value.c_str();
}

} // End of namespace Scumm
