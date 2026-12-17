/* mSCUMM — charge la bibliothèque de traduction en direct, si elle est présente. */

#define FORBIDDEN_SYMBOL_ALLOW_ALL
#include <dlfcn.h>

#include "common/config-manager.h"
#include "common/debug.h"

#include "common/mscumm_mt_loader.h"

namespace MscummMT {

typedef int (*LoadFunc)(const char *);
typedef int (*TranslateFunc)(const char *, char *, int);

static TranslateFunc s_translate = nullptr;

bool load() {
	if (!ConfMan.hasKey("mscumm_mt_dir") || ConfMan.get("mscumm_mt_dir").empty())
		return false;
	if (s_translate)
		return true;

#if defined(MACOSX)
	void *handle = dlopen("@executable_path/lib/libmscumm_mt.dylib", RTLD_NOW);
#else
	void *handle = dlopen("libmscumm_mt.so", RTLD_NOW);
#endif
	if (!handle) {
		warning("mSCUMM : traducteur introuvable (%s)", dlerror());
		return false;
	}
	LoadFunc loadModel = (LoadFunc)dlsym(handle, "mscumm_mt_load");
	TranslateFunc translateText = (TranslateFunc)dlsym(handle, "mscumm_mt_translate");
	if (!loadModel || !translateText || !loadModel(ConfMan.get("mscumm_mt_dir").c_str())) {
		warning("mSCUMM : modele de traduction introuvable");
		return false;
	}
	s_translate = translateText;
	return true;
}

Common::String translate(const Common::String &english) {
	if (!s_translate)
		return Common::String();
	char out[1024];
	const int length = s_translate(english.c_str(), out, sizeof(out));
	if (length <= 0)
		return Common::String();
	return Common::String(out, MIN<int>(length, sizeof(out) - 1));
}

} // End of namespace MscummMT
