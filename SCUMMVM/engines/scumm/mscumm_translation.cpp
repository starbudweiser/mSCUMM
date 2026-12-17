/* mSCUMM — traduction préparée : mscumm_fr.tsv dans le dossier du jeu (GPL-3.0). */

#include "common/file.h"
#include "common/mscumm_mt_loader.h"
#include "common/tokenizer.h"
#include "common/ustr.h"
#include "common/util.h"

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
		if (c == '\\' && i + 3 < text.size() && text[i + 1] == '0' && text[i + 2] == '0' &&
		    (text[i + 3] == '1' || text[i + 3] == '2' || text[i + 3] == '3' || text[i + 3] == '8' || text[i + 3] == '9')) {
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

// Verbes des jeux LucasArts : colonnes étroites, jamais confiés au traducteur.
const char *const kVerbs[][2] = {
	{"Push", "Pousse"}, {"Pull", "Tire"}, {"Give", "Donne"}, {"Open", "Ouvrir"}, {"Close", "Fermer"},
	{"Read", "Lire"}, {"Walk to", "Aller à"}, {"Pick up", "Prendre"}, {"What is", "Voir"},
	{"Unlock", "Déverr."}, {"New kid", "Perso"}, {"Use", "Utilise"}, {"Turn on", "Allumer"},
	{"Turn off", "Eteindre"}, {"Fix", "Réparer"}, {"Look at", "Examiner"}, {"Talk to", "Parler"},
	{"with", "avec"}, {"to", "à"}, {"on", "sur"}, {"in", "dans"}
};

// V1/V2 : 38 colonnes et 2 lignes par page, le surplus passe à la page suivante.
Common::String wrap(const Common::String &text) {
	Common::StringTokenizer words(text, " ");
	Common::String out, line;
	int lines = 0;
	while (!words.empty()) {
		const Common::String word = words.nextToken();
		if (!line.empty() && line.decode(Common::kUtf8).size() + 1 + word.decode(Common::kUtf8).size() > 38) {
			out += line;
			out += (++lines % 2) ? "\\001" : "\\003";
			line.clear();
		}
		if (!line.empty())
			line += ' ';
		line += word;
	}
	return out + line;
}

// Noms propres du générique (« Hal Barwood and Noah Falstein ») : à garder tels quels.
bool isProperNames(const Common::String &key) {
	const char *const common[] = {"The", "A", "An", "Of", "I", "You", "It", "He", "She", "We", "They",
		"This", "That", "My", "Your", "No", "Yes", "Oh", "Hey", "What", "How", "Why", "Who", "Where", "New"};
	Common::StringTokenizer words(key, " ");
	int names = 0;
	while (!words.empty()) {
		const Common::String word = words.nextToken();
		bool letters = false;
		for (uint i = 0; i < word.size(); ++i)
			letters |= Common::isAlpha(word[i]);
		if (!letters || word == "and")
			continue; // « & », remplissage
		if (!Common::isUpper(word[0]) || word.findFirstOf(",!?:;\\^\"") != Common::String::npos)
			return false;
		for (const char *c : common)
			if (word.equalsIgnoreCase(c))
				return false;
		++names;
	}
	return names >= 2 && names <= 4;
}

// « find that STATUE » : les mots criés perdent le traducteur, on les repasse en minuscules.
Common::String soften(const Common::String &text) {
	bool mixed = false;
	for (uint i = 0; i < text.size(); ++i)
		mixed |= Common::isLower(text[i]);
	if (!mixed)
		return text;
	Common::String out = text;
	for (uint i = 0, start = 0; i <= text.size(); ++i) {
		if (i < text.size() && Common::isAlpha(text[i]))
			continue;
		uint upper = start;
		while (upper < i && Common::isUpper(text[upper]))
			++upper;
		if (upper == i && i - start >= 3)
			for (uint j = start; j < i; ++j)
				out.setChar(tolower(out[j]), j);
		start = i + 1;
	}
	return out;
}

// Traduit une clé (avec ses codes de ligne et de page) par le traducteur embarqué.
Common::String translateLive(const Common::String &key, bool v2) {
	for (const auto &verb : kVerbs)
		if (key == verb[0])
			return verb[1];

	if (isProperNames(key)) {
		Common::String names = key;
		Common::replace(names, " and ", " et ");
		return names;
	}

	const bool name = !key.empty() && key.size() < 30 && key.findFirstOf(".!?^:") == Common::String::npos;
	Common::String result, page;
	for (uint i = 0; i <= key.size(); ++i) {
		const bool code = i + 3 < key.size() && key[i] == '\\' && key[i + 1] == '0' && key[i + 2] == '0';
		if (i == key.size() || (code && key[i + 3] == '3')) {
			if (!page.empty()) {
				Common::String french = MscummMT::translate(soften(page));
				if (french.empty())
					return Common::String();
				if (name && french.lastChar() == '.')
					french.deleteLastChar();
				result += v2 ? wrap(french) : french;
			}
			page.clear();
			if (code) {
				result += "\\003";
				i += 3;
			}
		} else if (code) {
			page += ' ';
			i += 3;
		} else if (key[i] == '^') {
			page += "...";
		} else {
			page += key[i];
		}
	}
	return result;
}

} // End of anonymous namespace

void ScummEngine::loadMSCUMMTranslation() {
	_mscummTranslation.clear();
	_mscummLive = false;
	if (_game.version > 6 || _game.heversion != 0 || _useCJKMode ||
	    (_language != Common::EN_ANY && _language != Common::UNK_LANG))
		return;

	Common::File file;
	if (!file.open("mscumm_fr.tsv")) {
		// Pas de fichier préparé : traduction en direct, si demandée.
		_mscummLive = MscummMT::load();
		return;
	}

	while (!file.eos()) {
		const Common::String line = file.readLine();
		const size_t tab = line.findFirstOf('\t');
		if (tab == Common::String::npos)
			continue;
		if (tab + 1 >= line.size())
			continue; // valeur vide : le texte disparaîtrait
		_mscummTranslation[Common::String(line.c_str(), tab)] =
		    encode(Common::String(line.c_str() + tab + 1), _game.version <= 2);
	}
}

const byte *ScummEngine::mscummTranslate(const byte *msg) {
	if (!msg || !isMSCUMMTranslated())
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
	if (it == _mscummTranslation.end()) {
		// En direct : au moins deux lettres à traduire ; le résultat est gardé.
		int letters = 0;
		for (uint i = 0; i < key.size() && letters < 2; ++i)
			letters = Common::isAlpha(key[i]) ? letters + 1 : 0;
		if (!_mscummLive || letters < 2)
			return msg;
		const Common::String french = translateLive(key, _game.version <= 2);
		// Un échec est mémorisé (valeur vide) : on ne relance pas le modèle à chaque image.
		_mscummTranslation[key] = french.empty() ? Common::String() : encode(french, _game.version <= 2);
		it = _mscummTranslation.find(key);
	}
	if (it->_value.empty())
		return msg;
	// Les tampons d'affichage de SCUMM sont petits (270 octets) : un texte trop long ferait quitter le jeu.
	if (prefix + it->_value.size() + 1 > 250)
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
