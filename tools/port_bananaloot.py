#!/usr/bin/env python3
"""
Erzeugt die Forever-Ordner BananaLoot/ und BananaLootRaider/ aus Checkouts der 1.12er Repos.

    python3 tools/port_bananaloot.py <Pfad BananaLoot-Checkout> <Pfad BananaLoot-Raider-Checkout> [Zielordner]
    LUAC50=<Pfad zu einem Lua-5.0-Pruefer (luac 5.0.3 -p)> python3 tools/port_bananaloot.py ...

* Die Quellen (1.12er Repos) werden NIE veraendert.
* Zielordner: Wurzel dieses Repos (dort entstehen BananaLoot/ und BananaLootRaider/).
* Von Hand gepflegt: tools/Loot_Forever.lua (wird in beide Ordner kopiert) und BananaGuild/Compat_Forever.lua (Quelle der Compat-Datei,
  wird in beide Ordner kopiert). Alle anderen .lua-Dateien werden aus den Quellen neu geschrieben.
* Regeln (RULES) gelten fuer alle Dateien, gezielte Aenderungen (PATCHES) muessen GENAU EINMAL passen, sonst bricht das Skript ab
  (damit eine neue BananaLoot-Version nicht still ohne Forever-Anpassung durchrutscht). Patches laufen VOR den Regeln.
* Danach wird jede Datei mit dem Lua-5.0-Pruefer getestet, wenn LUAC50 gesetzt ist.
"""
import os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, ".."))
if len(sys.argv) < 3 or not os.path.isdir(sys.argv[1]) or not os.path.isdir(sys.argv[2]):
    sys.exit(__doc__)
SRC_LOOT = os.path.abspath(sys.argv[1])
SRC_RAIDER = os.path.abspath(sys.argv[2])
OUT = os.path.abspath(sys.argv[3]) if len(sys.argv) > 3 else ROOT

# ---------------------------------------------------------------- Regeln fuer alle Dateien
NB = r"(?<![A-Za-z_.:\"])"   # kein Teil eines laengeren Namens / Methodenaufruf / Textschluessel
RULES = [
    (r'CreateFrame\("Slider", ("[^"]+"), ([A-Za-z_.]+), "UIPanelScrollBarTemplate"\)', r"BLCreateSlider(\1, \2)"),
    (NB + r"CreateFrame\(", "BBCreateFrame("),
    (NB + r"getglobal\(", "BBGetGlobal("),
    (r"string\.gfind\(", "BBgfind("),
    (NB + r"SendChatMessage\b(?!\s*=)", "BLSendChat"),
    (NB + r"SendAddonMessage\b(?!\s*=)", "BLSendAddon"),
    (NB + r"PlaySound\(", "BLPlaySound("),
    (NB + r"GetLootMethod\b", "BLGetLootMethod"),
    (NB + r"SetLootMethod\b", "BLSetLootMethod"),
    (NB + r"GetMasterLootCandidate\b", "BLMasterCandidate"),
    (NB + r"GetLootSlotInfo\b", "BLLootSlotInfo"),
    (NB + r"GetRaidRosterInfo\b", "BLRaidRoster"),
    (NB + r"StaticPopupDialogs\b", "BLPopupDialogs"),
    (NB + r"StaticPopup_Show\b", "BLPopupShow"),
]

# ---------------------------------------------------------------- gezielte Aenderungen: (Quelle, Datei) -> [(alt, neu)]
PATCHES = {}
def patch(src, fname, old, new):
    PATCHES.setdefault((src, fname), []).append((old, new))

# Absender von Addon-Nachrichten und Fluestern koennen in Forever "Name-Realm" heissen: Realm abschneiden (BLNorm)
patch("loot", "BananaLoot.lua",
      "BananaLoot:HandleWhisper(arg2, arg1)", "BananaLoot:HandleWhisper(BLNorm(arg2), arg1)")
patch("loot", "BananaLoot.lua",
      "BananaLoot:HandleCodeMessage(arg2, arg4, arg3)", "BananaLoot:HandleCodeMessage(arg2, BLNorm(arg4), arg3)")
patch("loot", "BananaLoot.lua",
      "BananaLoot:HandleRollSyncMessage(arg2, arg4)", "BananaLoot:HandleRollSyncMessage(arg2, BLNorm(arg4))")
patch("raider", "BananaLootRaider.lua",
      "BananaLootRaider:HandleCodeMessage(arg2, arg4, arg3)", "BananaLootRaider:HandleCodeMessage(arg2, BLNorm(arg4), arg3)")
patch("raider", "BananaLootRaider.lua",
      "BananaLootRaider:HandleRollSyncMessage(arg2, arg4)", "BananaLootRaider:HandleRollSyncMessage(arg2, BLNorm(arg4))")
patch("raider", "BananaLootRaider.lua",
      "BananaLootRaider_RollFor.HandleAddonMessage(arg2, arg4)", "BananaLootRaider_RollFor.HandleAddonMessage(arg2, BLNorm(arg4))")

# Shift-Klick auf ein Gegenstandsicon: Link ins Chat-Eingabefeld (ChatFrameEditBox gibt es in Forever nicht mehr)
patch("loot", "BananaLootUI.lua",
      """            and ChatFrameEditBox and ChatFrameEditBox:IsVisible() then
            ChatFrameEditBox:Insert(row.currentLink)
        end""",
      """            then
            BLChatInsert(row.currentLink)
        end""")

# LFM: der Klick auf "Start" darf direkt in den Weltkanal senden, der Zeitgeber nicht (siehe Loot_Forever.lua, BL_LFMClick)
patch("loot", "BananaLoot.lua",
      """    self.lfmRunning = true
    PostLFMMessage()
    return true""",
      """    self.lfmRunning = true
    BL_LFMClick = true
    PostLFMMessage()
    BL_LFMClick = nil
    return true""")

# Testlauf: statt die globalen Funktionen SendChatMessage/SendAddonMessage zu ersetzen (Taint), werden die BL-Haken gesetzt
patch("loot", "BananaLootTest.lua",
      """    origSendChatMessage = SendChatMessage
    origSendAddonMessage = SendAddonMessage
    SendChatMessage = TestSendChatMessage
    SendAddonMessage = TestSendAddonMessage""",
      """    origSendChatMessage = BLSendChatReal
    origSendAddonMessage = BLSendAddonReal
    BL_ChatHook = TestSendChatMessage
    BL_AddonHook = TestSendAddonMessage""")
patch("loot", "BananaLootTest.lua",
      """    if SendChatMessage == TestSendChatMessage then SendChatMessage = origSendChatMessage end
    if SendAddonMessage == TestSendAddonMessage then SendAddonMessage = origSendAddonMessage end""",
      """    if BL_ChatHook == TestSendChatMessage then BL_ChatHook = nil end
    if BL_AddonHook == TestSendAddonMessage then BL_AddonHook = nil end""")


# Minimap-Button: im Forever-Client ist die Minimap rund und groesser/anders skaliert -> Radius aus der Minimap-Breite
for _src, _f in (("loot", "BananaLootExtra.lua"), ("raider", "BananaLootRaiderUI.lua")):
    patch(_src, _f,
          """    local radius = 80
""",
          """    local radius = 80
    if BB_FOREVER and Minimap and Minimap.GetWidth then radius = Minimap:GetWidth() / 2 + 10 end
""")

# ---------------------------------------------------------------- .toc
TOC = """## Interface: 16001
## Title: {title}
## Title-deDE: {title}
## Notes: {notes}
## Notes-deDE: {notes_de}
## Author: BananaForge
## Version: {version}
## SavedVariables: {saved}
## X-Website: https://github.com/bananaforge/bananabankforever
"""
ADDONS = [
    dict(key="loot", name="BananaLoot", src=SRC_LOOT,
         title="BananaLoot |cff33ff99(SoftReserve + SR+)|r |cff66ccff(Forever)|r",
         notes="Master loot addon with chat-based soft reserves and local SR+ bonus - version for the OctoWoW Forever client (same folder also runs in the 1.12 client with Interface 11200).",
         notes_de="Masterloot-Addon mit Chat-Soft-Reserves und lokalem SR+ - Fassung fuer den OctoWoW-Forever-Client (derselbe Ordner laeuft im 1.12er Client mit Interface 11200).",
         saved="BananaLoot_DB", main="BananaLoot.lua",
         docs=["README.md", "CHANGELOG.md", "ANLEITUNG.txt", "LICENSE", "THIRD_PARTY_NOTICES.md"], dirs=["Icons"]),
    dict(key="raider", name="BananaLootRaider", src=SRC_RAIDER,
         title="BananaLoot Raider |cff33ff99(SR/Roll-Sync fuer Raider)|r |cff66ccff(Forever)|r",
         notes="Slim companion addon to BananaLoot for raiders (no master loot) - version for the OctoWoW Forever client (same folder also runs in the 1.12 client with Interface 11200).",
         notes_de="Schlankes Begleit-Addon zu BananaLoot fuer Raider (kein Masterloot) - Fassung fuer den OctoWoW-Forever-Client (derselbe Ordner laeuft im 1.12er Client mit Interface 11200).",
         saved="BananaLootRaider_DB", main="BananaLootRaider.lua",
         docs=["README.md", "CHANGELOG.md", "LICENSE", "THIRD_PARTY_NOTICES.md"], dirs=["Icons"]),
]
AUTHORED_FROM = {
    "Compat_Forever.lua": os.path.join(ROOT, "BananaGuild", "Compat_Forever.lua"),
    "Loot_Forever.lua": os.path.join(HERE, "Loot_Forever.lua"),
}

def build(a):
    out = os.path.join(OUT, a["name"])
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):                       # alte erzeugte Dateien entfernen
        if f.endswith(".lua") or f.endswith(".toc"):
            os.remove(os.path.join(out, f))
    toc_src = os.path.join(a["src"], a["name"] + ".toc")
    toc_lines = open(toc_src, encoding="utf-8").read().splitlines()
    version, files = "?", []
    for line in toc_lines:
        m = re.match(r"##\s*Version:\s*(\S+)", line)
        if m:
            version = m.group(1)
        if line.strip() and not line.startswith("#") and line.strip().endswith(".lua"):
            files.append(line.strip())
    problems, used = [], set()
    for f in files:
        text = open(os.path.join(a["src"], f), encoding="utf-8").read()
        for old, new in PATCHES.get((a["key"], f), []):
            n = text.count(old)
            if n != 1:
                problems.append("%s/%s: Patch passt %d mal (erwartet 1): %r" % (a["name"], f, n, old[:70]))
                continue
            text = text.replace(old, new, 1)
            used.add((a["key"], f, old))
        for pat, rep in RULES:
            text = re.sub(pat, rep, text)
        open(os.path.join(out, f), "w", encoding="utf-8", newline="\n").write(text)
    for (k, f), lst in PATCHES.items():
        if k == a["key"] and f not in files:
            problems.append("%s/%s: Datei fehlt in der .toc der Quelle, Patches nicht angewendet" % (a["name"], f))
    if problems:
        print("FEHLER:\n  " + "\n  ".join(problems))
        sys.exit(1)
    for name, path in AUTHORED_FROM.items():
        shutil.copyfile(path, os.path.join(out, name))
    order = ["Compat_Forever.lua", "Loot_Forever.lua"] + files
    toc = TOC.format(title=a["title"], notes=a["notes"], notes_de=a["notes_de"], version=version, saved=a["saved"])
    open(os.path.join(out, a["name"] + ".toc"), "w", encoding="utf-8", newline="\n").write(toc + "\n" + "\n".join(order) + "\n")
    for d in a["docs"]:
        p = os.path.join(a["src"], d)
        if os.path.exists(p):
            shutil.copyfile(p, os.path.join(out, d))
    for d in a["dirs"]:
        p, q = os.path.join(a["src"], d), os.path.join(out, d)
        if os.path.isdir(p):
            if os.path.isdir(q):
                shutil.rmtree(q)
            shutil.copytree(p, q)
    return version, len(files), sum(len(v) for (k, f), v in PATCHES.items() if k == a["key"])

def main():
    luac = os.environ.get("LUAC50")
    bad = []
    for a in ADDONS:
        version, n, p = build(a)
        print("%s %s: %d Dateien aus der Quelle, %d Patches angewendet." % (a["name"], version, n, p))
        if luac:
            out = os.path.join(OUT, a["name"])
            for f in sorted(os.listdir(out)):
                if f.endswith(".lua"):
                    r = subprocess.run([luac, "-p", os.path.join(out, f)], capture_output=True, text=True)
                    if r.returncode != 0:
                        bad.append(a["name"] + "/" + f + ": " + (r.stdout + r.stderr).strip())
    if luac:
        print("Lua 5.0 Parse-Test:", "alle ok" if not bad else "FEHLER\n  " + "\n  ".join(bad))
    else:
        print("Hinweis: LUAC50 nicht gesetzt, kein Lua-5.0-Parse-Test.")
    if bad:
        sys.exit(1)

main()
