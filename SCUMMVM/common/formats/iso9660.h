/* ScummVM - Graphic Adventure Engine
 *
 * mSCUMM extension: Read-only ISO-9660 / Joliet (.iso / .bin) Archive
 */

#ifndef COMMON_FORMATS_ISO9660_H
#define COMMON_FORMATS_ISO9660_H

#include "common/archive.h"
#include "common/path.h"

namespace Common {

/**
 * Open an ISO-9660 (.iso 2048 B/sector, or raw .bin 2352 B/sector) disc image
 * as a read-only Common::Archive. Returns nullptr if the file cannot be opened
 * or does not contain a valid ISO-9660 volume descriptor.
 */
Archive *createISO9660Archive(const Path &path);

} // namespace Common

#endif
