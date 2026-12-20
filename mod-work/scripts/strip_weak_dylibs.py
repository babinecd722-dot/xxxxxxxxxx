#!/usr/bin/env python3
"""Remove LC_LOAD_WEAK_DYLIB / LC_LOAD_DYLIB entries matching substrings from Mach-O."""
import struct
import sys

LC_LOAD_DYLIB = 0x0C
LC_LOAD_WEAK_DYLIB = 0x8000001C
LC_SEGMENT_64 = 0x19
LC_CODE_SIGNATURE = 0x1D

def read_u32(d, o):
    return struct.unpack_from("<I", d, o)[0]

def read_u64(d, o):
    return struct.unpack_from("<Q", d, o)[0]

def patch(path, needles):
    data = bytearray(open(path, "rb").read())
    if read_u32(data, 0) != 0xFEEDFACF:
        raise SystemExit("not MH_MAGIC_64")
    ncmds = read_u32(data, 16)
    sizeofcmds = read_u32(data, 20)
    hdr = 32
    off = hdr
    to_remove = []
    for _ in range(ncmds):
        cmd = read_u32(data, off)
        cmdsize = read_u32(data, off + 4)
        if cmd in (LC_LOAD_DYLIB, LC_LOAD_WEAK_DYLIB):
            name_off = off + read_u32(data, off + 8)
            end = data.find(b"\x00", name_off)
            name = data[name_off:end].decode("utf-8", "replace")
            if any(n in name for n in needles):
                to_remove.append((off, cmdsize, name))
        off += cmdsize
    if not to_remove:
        print("no matching load commands")
        return
    # Remove from end to start
    for off, cmdsize, name in sorted(to_remove, reverse=True):
        print("remove:", name)
        del data[off : off + cmdsize]
        ncmds -= 1
        sizeofcmds -= cmdsize
    struct.pack_into("<I", data, 16, ncmds)
    struct.pack_into("<I", data, 20, sizeofcmds)
    # Strip code signature if present
    off = hdr
    for _ in range(ncmds):
        cmd = read_u32(data, off)
        cmdsize = read_u32(data, off + 4)
        if cmd == LC_CODE_SIGNATURE:
            struct.pack_into("<I", data, off + 8, 0)
            struct.pack_into("<I", data, off + 12, 0)
        off += cmdsize
    open(path, "wb").write(data)

if __name__ == "__main__":
    path = sys.argv[1]
    needles = sys.argv[2:]
    patch(path, needles)