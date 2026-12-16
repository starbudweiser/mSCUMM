#ifndef SCUMM_MSCUMM_MT_LOADER_H
#define SCUMM_MSCUMM_MT_LOADER_H

#include "common/str.h"

namespace Scumm {
namespace MscummMT {

/** Vrai si la traduction en direct est demandée et disponible. */
bool load();
/** Traduit une réplique anglaise ; chaîne vide en cas d'échec. UTF-8. */
Common::String translate(const Common::String &english);

} // End of namespace MscummMT
} // End of namespace Scumm

#endif
