#!/usr/bin/env python3
"""Check .xlsx files against Apache POI's "Zip bomb detected" limit, and fix them.

Stata's putexcel adds a font and a cell-format entry for every formatted write,
so xl/styles.xml of a reg_*.xlsx file can grow to hundreds of identical lines.
Such a file compresses so well that Apache POI (which SimPaths uses to read the
parameter files) refuses it: the first kilobyte of compressed data expands to
more than 100 kB, below POI's MIN_INFLATE_RATIO of 0.01. Java then logs
"java.io.IOException: Zip bomb detected! ... Entry: xl/styles.xml" and the
coefficient maps of that file stay null.

This script only uses the Python standard library.

    python3 tools/xlsx_poi_zipcheck.py input/FI/*.xlsx            # check only
    python3 tools/xlsx_poi_zipcheck.py --fix input/FI/reg_health.xlsx

--fix rewrites a failing file so that each failing entry is stored without
compression (ratio 1.0). Every entry keeps byte-identical content and the same
order, so coefficients, covariances and sheets do not change; the file only
gets larger. A copy of the original is kept as <file>.bak.
"""
import os
import shutil
import sys
import zipfile
import zlib

MIN_INFLATE_RATIO = 0.01      # org.apache.poi.openxml4j.util.ZipSecureFile default
GRACE_ENTRY_SIZE = 100 * 1024  # POI does not check entries smaller than this
CHUNK = 1024                   # POI reads compressed data in 1 kB pieces


def entry_fails(zf, info):
    """Return (fails, raw, expanded) the way POI's threshold check sees it."""
    if info.compress_type == zipfile.ZIP_STORED:
        return False, info.compress_size, info.file_size
    with open(zf.filename, "rb") as fh:
        fh.seek(info.header_offset)
        header = fh.read(30)
        name_len = int.from_bytes(header[26:28], "little")
        extra_len = int.from_bytes(header[28:30], "little")
        fh.seek(info.header_offset + 30 + name_len + extra_len)
        data = fh.read(info.compress_size)
    dec = zlib.decompressobj(-15)
    raw = out = 0
    for i in range(0, len(data), CHUNK):
        piece = data[i:i + CHUNK]
        raw += len(piece)
        out += len(dec.decompress(piece))
        if out > GRACE_ENTRY_SIZE and raw / out < MIN_INFLATE_RATIO:
            return True, raw, out
    return False, raw, out


def check(path):
    bad = []
    with zipfile.ZipFile(path) as zf:
        for info in zf.infolist():
            fails, raw, out = entry_fails(zf, info)
            if fails:
                bad.append(info.filename)
                print(f"FAIL  {path}: {info.filename} raw {raw} / expanded {out} = {raw / out:.6f} < {MIN_INFLATE_RATIO}")
    if not bad:
        print(f"ok    {path}")
    return bad


def fix(path, bad):
    tmp = path + ".tmp"
    with zipfile.ZipFile(path) as src, zipfile.ZipFile(tmp, "w") as dst:
        for info in src.infolist():
            data = src.read(info.filename)
            new = zipfile.ZipInfo(info.filename, date_time=info.date_time)
            new.external_attr = info.external_attr
            new.compress_type = zipfile.ZIP_STORED if info.filename in bad else zipfile.ZIP_DEFLATED
            dst.writestr(new, data)
    with zipfile.ZipFile(path) as a, zipfile.ZipFile(tmp) as b:
        if [i.filename for i in a.infolist()] != [i.filename for i in b.infolist()] or \
                any(a.read(n) != b.read(n) for n in a.namelist()):
            os.remove(tmp)
            sys.exit(f"ERROR: rewritten {path} differs in content - original left unchanged")
    shutil.copy2(path, path + ".bak")
    os.replace(tmp, path)
    print(f"fixed {path} (original kept as {path}.bak)")
    if check(path):
        sys.exit(f"ERROR: {path} still fails after the fix")


def main(argv):
    do_fix = "--fix" in argv
    files = [a for a in argv if a != "--fix"]
    if not files:
        sys.exit(__doc__)
    any_bad = False
    for path in files:
        bad = check(path)
        if bad:
            any_bad = True
            if do_fix:
                fix(path, bad)
    if any_bad and not do_fix:
        print("Run again with --fix to repair the failing files.")


if __name__ == "__main__":
    main(sys.argv[1:])
