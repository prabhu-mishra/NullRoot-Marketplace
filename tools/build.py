#!/usr/bin/env python3
"""Build index.json from items/<kind>s/<id>/item.json, checking every item.

  python3 tools/build.py          write index.json
  python3 tools/build.py --check  only check (for pull requests)
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = "https://github.com/prabhu-mishra/NullRoot-Marketplace"
RAW = "https://raw.githubusercontent.com/prabhu-mishra/NullRoot-Marketplace/main/"
KINDS = {"themes": "theme", "wallpapers": "wallpaper", "plugins": "plugin", "widgets": "widget"}
NEED = ("id", "kind", "name", "author", "version", "license", "description", "source")


def old_popups(folder, rel):
    """Popups have to close on Esc and on a click anywhere else. BarPopup does;
    PopupWindow and HyprlandFocusGrab don't. A hover tip may be a PopupWindow:
    write "// hover tip" on its line."""
    errs = []
    for d, _, files in os.walk(folder):
        for n in sorted(files):
            if not n.endswith(".qml"):
                continue
            with open(os.path.join(d, n), encoding="utf-8") as f:
                for i, line in enumerate(f, 1):
                    code, _, note = line.partition("//")
                    m = re.search(r"\b(PopupWindow|HyprlandFocusGrab)\s*\{", code)
                    if m and not (m.group(1) == "PopupWindow" and "hover tip" in note):
                        where = os.path.join(rel, os.path.relpath(os.path.join(d, n), folder))
                        errs.append(f"{where}:{i}: use BarPopup, not {m.group(1)} (Esc and a click elsewhere must close it)")
    return errs


def check(folder, kind):
    errs = []
    p = os.path.join(folder, "item.json")
    try:
        it = json.load(open(p))
    except (OSError, ValueError) as e:
        return None, [f"{p}: {e}"]
    rel = os.path.relpath(folder, ROOT)
    for k in NEED:
        if not it.get(k):
            errs.append(f"{rel}: missing {k}")
    if it.get("id") != os.path.basename(folder):
        errs.append(f"{rel}: id must be the folder name")
    if not re.match(r"^[a-z0-9][a-z0-9-]{0,62}$", str(it.get("id", ""))):
        errs.append(f"{rel}: id: lowercase letters, digits and -")
    if it.get("kind") != kind:
        errs.append(f"{rel}: kind must be {kind}")
    if not re.match(r"^\d+\.\d+\.\d+$", str(it.get("version", ""))):
        errs.append(f"{rel}: version like 1.0.0")
    pv = it.get("preview", "")
    if pv and not pv.startswith("https://") and not os.path.isfile(os.path.join(ROOT, pv)):
        errs.append(f"{rel}: preview {pv} not found")
    src = it.get("source") or {}
    if "url" in src:
        if kind != "wallpaper":
            errs.append(f"{rel}: only wallpapers can be a single file")
        if not re.match(r"^[0-9a-f]{64}$", str(src.get("sha256", ""))):
            errs.append(f"{rel}: source.sha256 missing")
    elif "repo" in src:
        if not re.match(r"^[0-9a-f]{40}$", str(src.get("ref", ""))):
            errs.append(f"{rel}: source.ref must be a full commit hash (pinned)")
    elif "path" in src:
        if os.path.normpath(src["path"]) != rel:
            errs.append(f"{rel}: source.path must be {rel}")
    else:
        errs.append(f"{rel}: source needs path, repo+ref or url+sha256")
    if kind in ("plugin", "widget") and "path" in src and not os.path.isfile(os.path.join(folder, "plugin.json")):
        errs.append(f"{rel}: a plugin needs plugin.json")
    if kind in ("plugin", "widget") and "path" in src:
        errs += old_popups(folder, rel)
    if kind == "theme" and "path" in src and not os.path.isfile(os.path.join(folder, "theme.json")):
        errs.append(f"{rel}: a theme needs theme.json")
    return it, errs


def main():
    items, errs, seen = [], [], set()
    for d, kind in KINDS.items():
        base = os.path.join(ROOT, "items", d)
        for n in sorted(os.listdir(base)) if os.path.isdir(base) else []:
            f = os.path.join(base, n)
            if not os.path.isdir(f):
                continue
            it, e = check(f, kind)
            errs += e
            if it:
                if it.get("id") in seen:
                    errs.append(f"{n}: id used twice")
                seen.add(it.get("id"))
                items.append(it)
    if errs:
        print("\n".join(errs), file=sys.stderr)
        return 1
    print(f"{len(items)} items OK")
    if "--check" not in sys.argv:
        with open(os.path.join(ROOT, "index.json"), "w") as f:
            json.dump({"format": 1, "repo": REPO, "raw": RAW, "items": items}, f, indent=2)
            f.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
