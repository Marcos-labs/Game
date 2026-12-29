#!/usr/bin/env python3
"""Shrink textures for the Android build. Run after a first `godot --import`,
then import again. Changes only the .import settings, never the source assets."""
import pathlib, re

changed = 0
for f in pathlib.Path("assets").rglob("*.import"):
    s = f.read_text(encoding="utf-8")
    if 'importer="texture"' not in s or f.as_posix().startswith("assets/ui/"):
        continue
    n = re.sub(r"process/size_limit=\d+", "process/size_limit=512", s)
    n = re.sub(r"compress/mode=\d+", "compress/mode=2", n)
    if n != s:
        f.write_text(n, encoding="utf-8")
        changed += 1
print("textures limited to 512 px:", changed)
# Godot does not notice edited settings on its own: drop the cached textures.
stale = list(pathlib.Path(".godot/imported").glob("*.ctex")) if pathlib.Path(".godot").is_dir() else []
for c in stale:
    c.unlink()
    md5 = c.with_name(c.name.split(".s3tc.ctex")[0].split(".etc2.ctex")[0].split(".ctex")[0] + ".md5")
    md5.unlink(missing_ok=True)
print("cached textures dropped:", len(stale))
