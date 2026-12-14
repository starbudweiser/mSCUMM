/* ScummVM - Graphic Adventure Engine
 *
 * mSCUMM extension: Read-only ISO-9660 / Joliet (.iso / .bin) Archive
 */

#include "common/formats/iso9660.h"

#include "common/endian.h"
#include "common/fs.h"
#include "common/hashmap.h"
#include "common/hash-str.h"
#include "common/stream.h"
#include "common/textconsole.h"

namespace Common {

namespace {

static const uint32 kLogicalSectorSize = 2048;

class ISO9660SubStream : public SeekableReadStream {
public:
	ISO9660SubStream(SeekableReadStream *backing, uint32 startLba, uint32 byteSize,
	                 uint32 rawSectorSize, uint32 rawDataOffset)
		: _backing(backing),
		  _startLba(startLba),
		  _size(byteSize),
		  _rawSectorSize(rawSectorSize),
		  _rawDataOffset(rawDataOffset),
		  _pos(0),
		  _eos(false) {}

	~ISO9660SubStream() override {
		delete _backing;
	}

	bool eos() const override { return _eos; }
	int64 pos() const override { return _pos; }
	int64 size() const override { return _size; }

	bool seek(int64 offset, int whence = SEEK_SET) override {
		int64 next = _pos;
		if (whence == SEEK_SET)
			next = offset;
		else if (whence == SEEK_CUR)
			next += offset;
		else if (whence == SEEK_END)
			next = (int64)_size + offset;
		else
			return false;

		if (next < 0)
			return false;
		if (next > (int64)_size)
			next = _size;
		_pos = (uint32)next;
		_eos = false;
		return true;
	}

	uint32 read(void *dataPtr, uint32 dataSize) override {
		if (!_backing || _pos >= _size) {
			_eos = true;
			return 0;
		}
		uint32 remaining = _size - _pos;
		uint32 toRead = MIN(dataSize, remaining);
		if (toRead < dataSize)
			_eos = true;

		byte *dst = (byte *)dataPtr;
		uint32 totalRead = 0;

		if (_rawSectorSize == kLogicalSectorSize && _rawDataOffset == 0) {
			int64 absPos = (int64)_startLba * kLogicalSectorSize + _pos;
			if (!_backing->seek(absPos, SEEK_SET))
				return 0;
			totalRead = _backing->read(dst, toRead);
			_pos += totalRead;
			return totalRead;
		}

		while (totalRead < toRead) {
			uint32 sectorIdx = _pos / kLogicalSectorSize;
			uint32 sectorOff = _pos % kLogicalSectorSize;
			uint32 chunk = MIN(toRead - totalRead, kLogicalSectorSize - sectorOff);
			int64 absPos = (int64)(_startLba + sectorIdx) * _rawSectorSize + _rawDataOffset + sectorOff;
			if (!_backing->seek(absPos, SEEK_SET))
				break;
			uint32 got = _backing->read(dst + totalRead, chunk);
			if (got == 0)
				break;
			totalRead += got;
			_pos += got;
			if (got < chunk)
				break;
		}
		return totalRead;
	}

private:
	SeekableReadStream *_backing;
	uint32 _startLba;
	uint32 _size;
	uint32 _rawSectorSize;
	uint32 _rawDataOffset;
	uint32 _pos;
	bool _eos;
};

struct ISOEntry {
	Path path;
	uint32 lba;
	uint32 size;
	bool isDir;
};

static bool readLogicalSector(SeekableReadStream *s, uint32 lba, uint32 rawSectorSize, uint32 rawDataOffset, byte *buf) {
	int64 off = (int64)lba * rawSectorSize + rawDataOffset;
	if (!s->seek(off, SEEK_SET))
		return false;
	return s->read(buf, kLogicalSectorSize) == kLogicalSectorSize;
}

static bool detectSectorLayout(SeekableReadStream *s, uint32 &rawSectorSize, uint32 &rawDataOffset) {
	struct Candidate {
		uint32 sectorSize;
		uint32 dataOffset;
	};
	const Candidate candidates[] = {
		{ 2048, 0 },
		{ 2352, 16 },
		{ 2352, 24 },
	};
	byte buf[kLogicalSectorSize];
	for (const auto &c : candidates) {
		if (readLogicalSector(s, 16, c.sectorSize, c.dataOffset, buf)) {
			if (memcmp(buf + 1, "CD001", 5) == 0) {
				rawSectorSize = c.sectorSize;
				rawDataOffset = c.dataOffset;
				return true;
			}
		}
	}
	return false;
}

static String decodeIsoName(const byte *raw, uint8 len, bool joliet) {
	String out;
	if (joliet) {
		for (uint8 i = 0; i + 1 < len; i += 2) {
			uint16 ch = READ_BE_UINT16(raw + i);
			if (ch == 0)
				break;
			if (ch < 0x80) {
				out += (char)ch;
			} else if (ch < 0x800) {
				out += (char)(0xC0 | (ch >> 6));
				out += (char)(0x80 | (ch & 0x3F));
			} else {
				out += (char)(0xE0 | (ch >> 12));
				out += (char)(0x80 | ((ch >> 6) & 0x3F));
				out += (char)(0x80 | (ch & 0x3F));
			}
		}
	} else {
		for (uint8 i = 0; i < len; ++i) {
			if (raw[i] == 0)
				break;
			out += (char)raw[i];
		}
	}
	// Strip ";1" version suffix
	size_t semi = out.findLastOf(';');
	if (semi != String::npos)
		out.erase(semi);
	// Strip trailing dot if any (e.g., "FOO.")
	while (!out.empty() && out.lastChar() == '.')
		out.deleteLastChar();
	return out;
}

class ISO9660Archive : public Archive {
public:
	ISO9660Archive(const Path &imagePath, uint32 rawSectorSize, uint32 rawDataOffset)
		: _imagePath(imagePath), _rawSectorSize(rawSectorSize), _rawDataOffset(rawDataOffset) {}

	bool load(SeekableReadStream *s) {
		byte buf[kLogicalSectorSize];
		uint32 rootLba = 0;
		uint32 rootSize = 0;
		bool joliet = false;

		for (uint32 lba = 16; lba < 64; ++lba) {
			if (!readLogicalSector(s, lba, _rawSectorSize, _rawDataOffset, buf))
				break;
			if (memcmp(buf + 1, "CD001", 5) != 0)
				break;
			uint8 type = buf[0];
			if (type == 255)
				break;
			if (type == 1 && rootLba == 0) {
				rootLba = READ_LE_UINT32(buf + 156 + 2);
				rootSize = READ_LE_UINT32(buf + 156 + 10);
				joliet = false;
			} else if (type == 2) {
				// Joliet escape sequences: %/@, %/C, %/E
				if (buf[88] == 0x25 && buf[89] == 0x2F &&
				    (buf[90] == 0x40 || buf[90] == 0x43 || buf[90] == 0x45)) {
					rootLba = READ_LE_UINT32(buf + 156 + 2);
					rootSize = READ_LE_UINT32(buf + 156 + 10);
					joliet = true;
				}
			}
		}

		if (rootLba == 0 || rootSize == 0)
			return false;

		scanDirectory(s, rootLba, rootSize, "", joliet);
		return !_entries.empty();
	}

	bool hasFile(const Path &path) const override {
		String key = normalizeKey(path);
		return _entries.contains(key);
	}

	bool isPathDirectory(const Path &path) const override {
		String key = normalizeKey(path);
		if (!_entries.contains(key))
			return false;
		return _entries[key].isDir;
	}

	int listMembers(ArchiveMemberList &list) const override {
		int count = 0;
		for (const auto &kv : _entries) {
			if (!kv._value.isDir) {
				list.push_back(ArchiveMemberPtr(new GenericArchiveMember(kv._value.path, *this)));
				++count;
			}
		}
		return count;
	}

	const ArchiveMemberPtr getMember(const Path &path) const override {
		String key = normalizeKey(path);
		if (!_entries.contains(key))
			return ArchiveMemberPtr();
		return ArchiveMemberPtr(new GenericArchiveMember(_entries[key].path, *this));
	}

	SeekableReadStream *createReadStreamForMember(const Path &path) const override {
		String key = normalizeKey(path);
		if (!_entries.contains(key))
			return nullptr;
		const ISOEntry &e = _entries[key];
		if (e.isDir)
			return nullptr;
		FSNode node(_imagePath);
		SeekableReadStream *backing = node.createReadStream();
		if (!backing)
			return nullptr;
		return new ISO9660SubStream(backing, e.lba, e.size, _rawSectorSize, _rawDataOffset);
	}

private:
	static String normalizeKey(const Path &path) {
		String s = path.toString('/');
		s.toLowercase();
		while (s.hasPrefix("/"))
			s.deleteChar(0);
		return s;
	}

	void scanDirectory(SeekableReadStream *s, uint32 dirLba, uint32 dirSize, const String &prefix, bool joliet) {
		uint32 sectors = (dirSize + kLogicalSectorSize - 1) / kLogicalSectorSize;
		if (sectors == 0 || sectors > 4096)
			return;
		HashMap<uint32, bool> visitedDirs;
		visitedDirs[dirLba] = true;
		scanDirectoryInternal(s, dirLba, dirSize, prefix, joliet, visitedDirs, 0);
	}

	void scanDirectoryInternal(SeekableReadStream *s, uint32 dirLba, uint32 dirSize, const String &prefix, bool joliet, HashMap<uint32, bool> &visitedDirs, int depth) {
		if (depth > 32)
			return;
		uint32 sectors = (dirSize + kLogicalSectorSize - 1) / kLogicalSectorSize;
		if (sectors == 0 || sectors > 4096)
			return;

		byte sectorBuf[kLogicalSectorSize];
		for (uint32 sec = 0; sec < sectors; ++sec) {
			if (!readLogicalSector(s, dirLba + sec, _rawSectorSize, _rawDataOffset, sectorBuf))
				break;

			uint32 pos = 0;
			while (pos + 33 <= kLogicalSectorSize) {
				uint8 recLen = sectorBuf[pos];
				if (recLen == 0)
					break;
				if (pos + recLen > kLogicalSectorSize)
					break;

				uint32 extentLba = READ_LE_UINT32(sectorBuf + pos + 2);
				uint32 dataLen = READ_LE_UINT32(sectorBuf + pos + 10);
				uint8 flags = sectorBuf[pos + 25];
				uint8 nameLen = sectorBuf[pos + 32];

				if (pos + 33 + nameLen <= pos + recLen && nameLen > 0) {
					// Skip "." (0x00) and ".." (0x01)
					if (!(nameLen == 1 && (sectorBuf[pos + 33] == 0x00 || sectorBuf[pos + 33] == 0x01))) {
						String name = decodeIsoName(sectorBuf + pos + 33, nameLen, joliet);
						if (!name.empty()) {
							String rel = prefix.empty() ? name : (prefix + "/" + name);
							String key = rel;
							key.toLowercase();
							bool isDir = (flags & 0x02) != 0;

							if (!_entries.contains(key)) {
								ISOEntry entry;
								entry.path = Path(rel, '/');
								entry.lba = extentLba;
								entry.size = dataLen;
								entry.isDir = isDir;
								_entries[key] = entry;
							}

							if (isDir && extentLba != 0 && !visitedDirs.contains(extentLba)) {
								visitedDirs[extentLba] = true;
								scanDirectoryInternal(s, extentLba, dataLen, rel, joliet, visitedDirs, depth + 1);
							}
						}
					}
				}
				pos += recLen;
			}
		}
	}

	Path _imagePath;
	uint32 _rawSectorSize;
	uint32 _rawDataOffset;
	HashMap<String, ISOEntry> _entries;
};

} // namespace

Archive *createISO9660Archive(const Path &path) {
	FSNode node(path);
	if (!node.exists() || node.isDirectory())
		return nullptr;

	SeekableReadStream *s = node.createReadStream();
	if (!s)
		return nullptr;

	uint32 rawSectorSize = 0;
	uint32 rawDataOffset = 0;
	if (!detectSectorLayout(s, rawSectorSize, rawDataOffset)) {
		delete s;
		return nullptr;
	}

	ISO9660Archive *arc = new ISO9660Archive(path, rawSectorSize, rawDataOffset);
	bool ok = arc->load(s);
	delete s;
	if (!ok) {
		delete arc;
		return nullptr;
	}
	return arc;
}

} // namespace Common
