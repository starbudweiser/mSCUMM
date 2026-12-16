#include "mscumm_mt.h"

#include <cstdio>
#include <cstring>
#include <memory>
#include <string>
#include <vector>

#include "translator/parser.h"
#include "translator/response.h"
#include "translator/response_options.h"
#include "translator/service.h"

using namespace marian::bergamot;

namespace {
std::unique_ptr<BlockingService> service;
std::shared_ptr<TranslationModel> model;

bool readable(const std::string &path) {
	FILE *f = std::fopen(path.c_str(), "rb");
	if (f)
		std::fclose(f);
	return f != nullptr;
}
} // namespace

extern "C" __attribute__((visibility("default"))) int mscumm_mt_load(const char *model_dir) {
	if (model)
		return 1;
	const std::string dir = model_dir;
	const std::string weights = dir + "/model.enfr.intgemm.alphas.bin";
	const std::string vocab = dir + "/vocab.enfr.spm";
	const std::string shortlist = dir + "/lex.50.50.enfr.s2t.bin";
	// Marian arrête le programme sur un fichier absent : on vérifie avant.
	if (!readable(weights) || !readable(vocab) || !readable(shortlist))
		return 0;
	const std::string config =
	    "models: [\"" + weights + "\"]\n"
	    "vocabs: [\"" + vocab + "\", \"" + vocab + "\"]\n"
	    "shortlist: [\"" + shortlist + "\", false]\n"
	    "beam-size: 1\nnormalize: 1.0\nword-penalty: 0\nmax-length-break: 128\n"
	    "mini-batch-words: 1024\nworkspace: 128\nmax-length-factor: 2.0\nskip-cost: true\n"
	    "cpu-threads: 1\nquiet: true\nquiet-translation: true\n"
	    "gemm-precision: int8shiftAlphaAll\nalignment: soft\n";
	BlockingService::Config serviceConfig;
	service.reset(new BlockingService(serviceConfig));
	model = std::make_shared<TranslationModel>(parseOptionsFromString(config, false), MemoryBundle{});
	return 1;
}

extern "C" __attribute__((visibility("default"))) int mscumm_mt_translate(const char *english, char *french, int size) {
	if (!model || !english || size <= 1)
		return 0;
	std::vector<std::string> source{std::string(english)};
	std::vector<ResponseOptions> options(1);
	const std::vector<Response> result = service->translateMultiple(model, std::move(source), options);
	if (result.empty())
		return 0;
	const std::string &text = result.front().target.text;
	const int length = static_cast<int>(text.size()) < size - 1 ? static_cast<int>(text.size()) : size - 1;
	std::memcpy(french, text.data(), length);
	french[length] = 0;
	return length;
}
