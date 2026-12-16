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
// V1/V2 : accents placés sur des signes ASCII ; ensuite : page de codes DOS 850.
Common::String encode(const Common::String &utf8, bool v2) {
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
		} else if (v2) {
			for (const Accent &a : kAccents) {
				if (a.unicode == c) {
					out += a.code;
					break;
				}
			}
		} else if (c == 0x153 || c == 0x152) {
			out += c == 0x153 ? "oe" : "Oe";
		} else if (c == 0x202F || c == 0xA0) {
			out += ' ';
		} else {
			out += Common::U32String(text.c_str() + i, 1).encode(Common::kDos850);
		}
	}
	return out;
}

// Codes à deux octets d'argument (voix, animation, variables) : tout sauf 1, 2, 3 et 8.
bool hasArgument(byte code) {
	return code != 1 && code != 2 && code != 3 && code != 8;
}

} // End of anonymous namespace

void ScummEngine::loadMSCUMMTranslation() {
	_mscummTranslation.clear();
	if (_game.version > 6 || _game.heversion != 0 || _useCJKMode ||
	    (_language != Common::EN_ANY && _language != Common::UNK_LANG))
		return;

	Common::File file;
	if (!file.open("mscumm_fr.tsv"))
		return;

	while (!file.eos()) {
		const Common::String line = file.readLine();
		const size_t tab = line.findFirstOf('\t');
		if (tab == Common::String::npos)
			continue;
		_mscummTranslation[Common::String(line.c_str(), tab)] =
		    encode(Common::String(line.c_str() + tab + 1), _game.version <= 2);
	}
}

const byte *ScummEngine::mscummTranslate(const byte *msg) {
	if (!msg || _mscummTranslation.empty())
		return msg;

	// Les codes de tête (voix, animation) sont recopiés devant la traduction.
	const byte *p = msg;
	while (p[0] == 0xFF && (p[1] == 9 || p[1] == 10))
		p += 4;
	const uint prefix = p - msg;

	// Même normalisation que traduire.py.
	Common::String key;
	bool space = false;
	for (; *p; ++p) {
		if (*p == 0xFF) {
			const byte code = p[1];
			if (code != 1 && code != 3)
				return msg;
			if (space)
				key += ' ';
			space = false;
			key += Common::String::format("\\%03d", code);
			++p;
		} else if (*p >= 0x80) {
			return msg;
		} else if (*p <= ' ') {
			space = !key.empty();
		} else if (*p != '@') {
			if (space)
				key += ' ';
			space = false;
			key += (char)*p;
		}
	}

	Common::StringMap::const_iterator it = _mscummTranslation.find(key);
	if (it == _mscummTranslation.end())
		return msg;

	// Plusieurs tampons : un nom d'objet peut être demandé pendant une autre traduction.
	Common::Array<byte> &out = _mscummBuffers[_mscummBuffer = (_mscummBuffer + 1) % ARRAYSIZE(_mscummBuffers)];
	out.clear();
	for (uint i = 0; i < prefix; ++i)
		out.push_back(msg[i]);
	for (uint i = 0; i < it->_value.size(); ++i)
		out.push_back(it->_value[i]);
	out.push_back(0);
	return &out[0];
}

Common::U32String ScummEngine::mscummDecode(const Common::String &text) const {
	if (_game.version > 2)
		return Common::U32String(text, Common::kDos850);

	// V1/V2 : les signes ASCII détournés redeviennent des lettres accentuées.
	Common::U32String out;
	for (uint i = 0; i < text.size(); ++i) {
		uint32 c = (byte)text[i];
		for (const Accent &a : kAccents) {
			if (a.unicode >= 0xE0 && a.unicode <= 0xFF && a.unicode != 0xEB && (byte)a.code[0] == c) {
				c = a.unicode;
				break;
			}
		}
		out += c;
	}
	return out;
}

} // End of namespace Scumm
