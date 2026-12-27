#!/usr/bin/env python3
"""Trim unused classes from JavaHost's internal libraries and drop dead jars.

Only build-time/runtime support libraries are trimmed; libraries plugins commonly
call (okhttp, okio, fastjson, jsoup, gson, json, kotlin-stdlib, Android SDK, JNA,
unidbg, unicorn, keystone, capstone) are left intact.
"""
import os
import sys
import zipfile

host = sys.argv[1]
lib = os.path.join(host, "lib")
DEAD = [
    "core-3.5.3.jar",
    "mbassador-1.3.2.jar",
    "asm-util-9.10.1.jar",
    "util-2.5.2.jar",
]
TRIM = [
    "d2j-external-2.4.37.jar",
    "guava-27.1-android.jar",
    "commons-collections4-4.4.jar",
    "dexlib2-2.5.2.jar",
]
for name in DEAD:
    p = os.path.join(lib, name)
    if os.path.exists(p):
        try:
            os.remove(p)
        except OSError:
            pass

try:
    entries = sorted(os.listdir(lib))
except OSError:
    entries = []
jars = [os.path.join(host, "host.jar")] + [os.path.join(lib, f) for f in entries if f.endswith(".jar")]
class_data = {}
jar_classes = {}
for j in jars:
    with zipfile.ZipFile(j) as z:
        d = {}
        for i in z.infolist():
            if i.filename.endswith(".class"):
                d[i.filename[:-6].encode()] = (i, z.read(i))
        jar_classes[j] = d
        class_data[j] = d

for name in TRIM:
    target = os.path.join(lib, name)
    if not os.path.exists(target):
        continue
    infos = class_data[target]
    other = []
    for j in jars:
        if j == target:
            continue
        other.extend(data for _, (_, data) in class_data[j].items())
    blob = b"\0".join(other)
    live = {c for c in infos if c in blob}
    changed = True
    while changed:
        changed = False
        lb = b"\0".join(infos[c][1] for c in live)
        for c in infos:
            if c not in live and c in lb:
                live.add(c)
                changed = True
    # keep inner classes of live classes
    live |= {c for c in infos if any(c.startswith(live_cls + b"$") for live_cls in list(live))}
    if not live:
        continue
    with zipfile.ZipFile(target) as old, zipfile.ZipFile(target + ".tmp", "w", zipfile.ZIP_DEFLATED, compresslevel=9) as new:
        for info in old.infolist():
            if info.is_dir():
                continue
            key = info.filename[:-6].encode() if info.filename.endswith(".class") else None
            if key is not None and key not in live:
                continue
            new.writestr(info.filename, old.read(info.filename))
    os.replace(target + ".tmp", target)
