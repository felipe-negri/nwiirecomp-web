#!/usr/bin/env python3
"""Extract sys/ (boot.bin, bi2.bin, apploader.img, main.dol, fst.bin) from a GameCube ISO/GCM.

Usage: gc_sys.py <disc.iso> <outdir> [--files]   (--files also extracts files/)
Wii discs are encrypted and not handled here.
"""
import os
import struct
import sys


def be32(b, o):
    return struct.unpack_from(">I", b, o)[0]


def dol_size(hdr):
    end = 0x100
    for i in range(18):
        off, size = be32(hdr, i * 4), be32(hdr, 0x90 + i * 4)
        if size:
            end = max(end, off + size)
    return end


def main(iso, out, with_files):
    os.makedirs(os.path.join(out, "sys"), exist_ok=True)
    with open(iso, "rb") as f:
        boot = f.read(0x440)
        if be32(boot, 0x1C) != 0xC2339F3D:
            sys.exit("not a GameCube disc (magic at 0x1C missing)")
        bi2 = f.read(0x2000)
        dol_off, fst_off, fst_size = be32(boot, 0x420), be32(boot, 0x424), be32(boot, 0x428)
        f.seek(0x2440)
        ah = f.read(0x20)
        app = ah + f.read(be32(ah, 0x14) + be32(ah, 0x18))
        f.seek(dol_off)
        hdr = f.read(0x100)
        dol = hdr + f.read(dol_size(hdr) - 0x100)
        f.seek(fst_off)
        fst = f.read(fst_size)
    for name, data in (("boot.bin", boot), ("bi2.bin", bi2), ("apploader.img", app),
                       ("main.dol", dol), ("fst.bin", fst)):
        with open(os.path.join(out, "sys", name), "wb") as w:
            w.write(data)
    n = extract_files(iso, fst, os.path.join(out, "files")) if with_files else 0
    print(boot[:6].decode("ascii", "replace"), "dol", len(dol), "bytes,", n, "files")


def extract_files(iso, fst, root):
    count = be32(fst, 8)
    names = count * 12
    # parent dir path for each directory entry; dir entry i covers entries (i, next)
    stack = [(count, root)]
    os.makedirs(root, exist_ok=True)
    n = 0
    with open(iso, "rb") as f:
        for i in range(1, count):
            while i >= stack[-1][0]:
                stack.pop()
            flags_name, a, b = struct.unpack_from(">III", fst, i * 12)
            off = names + (flags_name & 0xFFFFFF)
            name = fst[off:fst.index(b"\0", off)].decode("shift_jis", "replace")
            if "/" in name or name in ("", ".", ".."):
                sys.exit(f"bad FST name {name!r}")
            path = os.path.join(stack[-1][1], name)
            if flags_name >> 24:
                os.makedirs(path, exist_ok=True)
                stack.append((b, path))
                continue
            f.seek(a)
            with open(path, "wb") as w:
                left = b
                while left:
                    chunk = f.read(min(left, 1 << 22))
                    if not chunk:
                        sys.exit(f"short read in {path}")
                    w.write(chunk)
                    left -= len(chunk)
            n += 1
    return n


if __name__ == "__main__":
    if len(sys.argv) not in (3, 4) or sys.argv[3:] not in ([], ["--files"]):
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2], sys.argv[3:] == ["--files"])
