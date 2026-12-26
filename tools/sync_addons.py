#!/usr/bin/env python3
"""Bringt alle Addon-Ordner auf einen gemeinsamen Stand (nach jeder Aenderung und nach jedem port_*.py ausfuehren).

    python3 tools/sync_addons.py            # schreiben
    python3 tools/sync_addons.py --check    # nur pruefen (Exit-Code 1 bei Abweichung)

* BananaBank/Compat_Forever.lua ist die Vorlage und wird in alle anderen Addons kopiert.
* tools/Loot_Forever.lua wird nach BananaLoot/ und BananaLootRaider/ kopiert.
* <Addon>.toc (1.12er Client, Interface 11200) ist die Vorlage fuer <Addon>_Mainline.toc und
  <Addon>_Camelot.toc (Forever-Client, Interface 16001).
* LUAC50=<Pfad zu luac 5.0.3>: zusaetzlich Lua-5.0-Parse-Test aller Dateien.
"""
import os, re, subprocess, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
ADDONS = ["BananaBank", "BananaCraft", "BananaGuild", "BananaLoot", "BananaLootRaider", "BananaLootline"]
TOC_ONLY = ["BananaForeverTest"]
IFACE_112, IFACE_FOREVER = b"11200", b"16001"

def read(p):
    with open(p, "rb") as f:
        return f.read()

def make_toc(src_toc, first_files):
    """1.12er .toc (bytes) aus der .toc des Original-Repos: Kopf bleibt, first_files kommen vor alle anderen Dateien."""
    out, started = [], False
    for ln in src_toc.replace(b"\r\n", b"\n").rstrip(b"\n").split(b"\n"):
        if ln.startswith(b"## Interface:"):
            ln = b"## Interface: " + IFACE_112
        elif ln.strip() == b"## Author: Du":
            ln = b"## Author: BananaForge"
        if ln.strip().decode("latin-1") in first_files:
            continue
        if not started and ln.strip() and not ln.startswith(b"#"):
            started = True
            out += [f.encode() for f in first_files]
        out.append(ln)
    return b"\n".join(out) + b"\n"

def sync(root=ROOT, check=False, addons=None):
    diffs, bad = [], []
    def put(path, data):
        if os.path.exists(path) and read(path) == data:
            return
        diffs.append(os.path.relpath(path, root))
        if not check:
            with open(path, "wb") as f:
                f.write(data)
    compat = read(os.path.join(root, "BananaBank", "Compat_Forever.lua"))
    for a in ADDONS + TOC_ONLY:
        d = os.path.join(root, a)
        if not os.path.isdir(d) or (addons and a not in addons):
            continue
        if a in ADDONS:
            put(os.path.join(d, "Compat_Forever.lua"), compat)
        if a in ("BananaLoot", "BananaLootRaider"):
            put(os.path.join(d, "Loot_Forever.lua"), read(os.path.join(root, "tools", "Loot_Forever.lua")))
        toc = read(os.path.join(d, a + ".toc"))
        if not toc.startswith(b"## Interface: " + IFACE_112 + b"\n"):
            bad.append(a + ".toc: erste Zeile muss '## Interface: 11200' sein")
        files = [l.strip().decode("latin-1") for l in toc.split(b"\n") if l.strip() and not l.startswith(b"#")]
        if a in ADDONS and files[0] != "Compat_Forever.lua":
            bad.append(a + ".toc: Compat_Forever.lua muss die erste Datei sein")
        for f in files:
            p = os.path.join(d, f.replace("\\", "/"))
            if not os.path.isfile(p):
                bad.append("%s.toc: %s fehlt" % (a, f))
            elif os.environ.get("LUAC50"):
                r = subprocess.run([os.environ["LUAC50"], "-p", p], capture_output=True, text=True)
                if r.returncode != 0:
                    bad.append("Lua 5.0: %s/%s: %s" % (a, f, (r.stdout + r.stderr).strip()))
        forever = re.sub(rb"^## Interface: .*$", b"## Interface: " + IFACE_FOREVER, toc, flags=re.M)
        for suf in ("Mainline", "Camelot"):
            put(os.path.join(d, "%s_%s.toc" % (a, suf)), forever)
    return diffs, bad

if __name__ == "__main__":
    check = "--check" in sys.argv[1:]
    diffs, bad = sync(check=check)
    for x in diffs:
        print(("weicht ab: " if check else "geschrieben: ") + x)
    for x in bad:
        print("FEHLER: " + x)
    if not diffs and not bad:
        print("alles auf gleichem Stand")
    sys.exit(1 if bad or (check and diffs) else 0)
