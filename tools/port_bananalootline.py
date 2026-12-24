#!/usr/bin/env python3
"""
Erzeugt den Forever-Ordner BananaLootline/ aus einem Checkout des 1.12er BananaLootline.

    python3 tools/port_bananalootline.py <Pfad zum BananaLootline-Checkout> [Zielordner]
    LUAC50=<Pfad zu luac 5.0.3> python3 tools/port_bananalootline.py <Pfad>     # dazu Lua-5.0-Parse-Test

* Die Quelle (1.12er Repo) wird NIE veraendert.
* Von Hand gepflegt und stehen gelassen: BananaLootline/Compat_Forever.lua (Kopie aus BananaBank/),
  BananaLootline/Lootline_Forever.lua. BananaPresence.lua kommt aus BananaBank/ (dieselbe Forever-Fassung fuer alle).
* Alle uebrigen Dateien werden aus der Quelle neu geschrieben, nach festen Regeln (RULES) und gezielten
  Aenderungen (PATCHES). Jede gezielte Aenderung muss GENAU EINMAL passen, sonst bricht das Skript ab
  (damit eine neue Lootline-Version nicht still ohne Forever-Anpassung durchrutscht).
"""
import os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, ".."))
SRC = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else None
OUT = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else os.path.join(ROOT, "BananaLootline")
if not SRC or not os.path.isfile(os.path.join(SRC, "BananaLootline.toc")):
    sys.exit(__doc__)

AUTHORED = {"Compat_Forever.lua", "Lootline_Forever.lua"}
SHARED = {"BananaPresence.lua": os.path.join(ROOT, "BananaBank", "BananaPresence.lua"),
          "Compat_Forever.lua": os.path.join(ROOT, "BananaBank", "Compat_Forever.lua")}
COPY_DIRS = ["Images"]
COPY_FILES = ["LICENSE", "CHANGELOG.md"]

# ---------------------------------------------------------------- Regeln fuer alle Code-Dateien (nicht Locale.lua, nicht Data/)
RULES = [
    (r"(?<![A-Za-z_])CreateFrame\(", "BBCreateFrame("),
    (r"(?<![A-Za-z_])getglobal\(", "BBGetGlobal("),
    (r"string\.gfind\(", "BBgfind("),
    (r"(?<![A-Za-z_])PlaySound\(", "BBPlaySound("),
    # Platznamen, die der moderne Client nicht mehr kennt, werfen einen Fehler: eigener Wrapper mit fester Nummer
    (r"(?<![A-Za-z_])GetInventorySlotInfo\b", "BLLSlotInfo"),
    # Talente, Ruf, Addon-Liste: Rueckgabewerte in der 1.12-Reihenfolge (Lootline_Forever.lua)
    (r"(?<![A-Za-z_])GetNumTalentTabs\b", "BLLGetNumTalentTabs"),
    (r"(?<![A-Za-z_])GetTalentTabInfo\b", "BLLGetTalentTabInfo"),
    (r"(?<![A-Za-z_])GetNumFactions\b", "BLLGetNumFactions"),
    (r"(?<![A-Za-z_])GetFactionInfo\b", "BLLGetFactionInfo"),
    (r"(?<![A-Za-z_])GetNumAddOns\b", "BLLGetNumAddOns"),
    (r"(?<![A-Za-z_])GetAddOnInfo\b", "BLLGetAddOnInfo"),
    # Dropdown-Eintraege: Forever ruft func(button, arg1, arg2, checked) auf und setzt kein 'this'.
    # 1.12 ruft func(arg1, arg2) (hier immer nil) und setzt 'this' auf den Knopf.
    (r"\.func = function\(\)", ".func = function(btn) local this = btn or this;"),
]

# ---------------------------------------------------------------- gezielte Aenderungen: Datei -> [(alt, neu)]
PATCHES = {}
def patch(fname, old, new):
    PATCHES.setdefault(fname, []).append((old, new))

# Sources: Tooltip-Hooks. 1.12 ersetzt GameTooltip.SetHyperlink & Co. In Forever wuerde das GameTooltip tainten:
# dort nur mitlesen (hooksecurefunc), den Link liefert GameTooltip:GetItem().
patch("Sources.lua",
"""local origSetHyperlink = GameTooltip.SetHyperlink
GameTooltip.SetHyperlink = function(self, link)""",
"""if BB_FOREVER then
  local function TipLink(self)
    if not self.GetItem then return nil end
    local ok, _, l = pcall(self.GetItem, self)
    if not ok or not l or (issecretvalue and issecretvalue(l)) then return nil end
    return l
  end
  local names = { "SetHyperlink", "SetBagItem", "SetInventoryItem", "SetLootItem" }
  for i = 1, table.getn(names) do
    if GameTooltip[names[i]] and hooksecurefunc then
      hooksecurefunc(GameTooltip, names[i], function(self)
        local l = TipLink(self)
        pendingLink = l
        if l then pcall(AppendSources, self, l) end
      end)
    end
  end
  if GameTooltip.HookScript then
    GameTooltip:HookScript("OnHide", function()
      lastTooltipItem = nil
      pendingLink = nil
    end)
  end
else
local origSetHyperlink = GameTooltip.SetHyperlink
GameTooltip.SetHyperlink = function(self, link)""")
patch("Sources.lua",
"""GameTooltip.Hide = function(self)
  lastTooltipItem = nil
  pendingLink = nil
  origHide(self)
end""",
"""GameTooltip.Hide = function(self)
  lastTooltipItem = nil
  pendingLink = nil
  origHide(self)
end
end""")

# Minimap-Knopf: Masse des Forever-Clients (wie BananaBank): Rahmen 50x50, Symbol 19x19, Abstand nach Kartengroesse
patch("MinimapButton.lua",
"""  self.button:SetPoint("CENTER", Minimap, "CENTER",
    math.cos(a) * RADIUS, math.sin(a) * RADIUS)""",
"""  local r = RADIUS
  if BB_FOREVER and Minimap.GetWidth then r = Minimap:GetWidth() / 2 + 10 end
  self.button:SetPoint("CENTER", Minimap, "CENTER",
    math.cos(a) * r, math.sin(a) * r)""")
patch("MinimapButton.lua",
"""  icon:SetWidth(24); icon:SetHeight(24)
  icon:SetPoint("CENTER", b, "CENTER", 0, 1)""",
"""  icon:SetWidth(24); icon:SetHeight(24)
  icon:SetPoint("CENTER", b, "CENTER", 0, 1)
  if BB_FOREVER then
    b:SetWidth(31); b:SetHeight(31)
    icon:SetWidth(19); icon:SetHeight(19)
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", b, "TOPLEFT", 6, -6)
  end""")
patch("MinimapButton.lua",
"""  border:SetWidth(56); border:SetHeight(56)""",
"""  border:SetWidth(56); border:SetHeight(56)
  if BB_FOREVER then border:SetWidth(50); border:SetHeight(50) end""")

# UI: Charakterwerte. Im Forever-Client koennen Kampfwerte "geheim" sein (Rechnen wirft einen Fehler): dann leer lassen
patch("UI.lua",
"""    local rows = StatRows(cat)""",
"""    local rows
    if BB_FOREVER then
      local okRows, r = pcall(StatRows, cat)
      rows = okRows and r or {}
      if not okRows and BBFLog then BBFLog("Lootline: Charakterwerte " .. tostring(cat) .. ": " .. tostring(r)) end
    else
      rows = StatRows(cat)
    end""")

# Core: /bll spec listet die Talentbaeume; in Forever kann die Funktion fehlen
patch("Core.lua",
"""    for i = 1, BLLGetNumTalentTabs() do""",
"""    for i = 1, (BLLGetNumTalentTabs and BLLGetNumTalentTabs() or 0) do""")
# Core: Lademeldung nennt die Forever-Fassung und den Diagnosebefehl
patch("Core.lua",
"""    BLL:Print(L["LOADED"] .. " |cff666666(v" .. (BLL:Version() or "?") .. ")|r")""",
"""    BLL:Print(L["LOADED"] .. " |cff666666(v" .. (BLL:Version() or "?") .. ")|r"
      .. (BB_FOREVER and " |cff66ccffForever|r |cff666666/bllfe|r" or ""))""")


def apply_rules(text):
    for pat, rep in RULES:
        text = re.sub(pat, rep, text)
    return text


def port_toc(text):
    lines = text.splitlines()
    out, files_started = [], False
    for ln in lines:
        if ln.startswith("## Interface:"):
            out.append("## Interface: 16001")
            continue
        if ln.startswith("## Title:"):
            out.append(ln + " |cff66ccff(Forever)|r")
            continue
        if ln.startswith("## Notes:"):
            out.append(ln + " - Fassung fuer den OctoWoW-Forever-Client (im 1.12er Client mit Interface 11200 nutzbar).")
            continue
        if not files_started and ln.strip() and not ln.startswith("##"):
            files_started = True
            while out and out[-1] == "":
                out.pop()
            out.append("## X-Website: https://github.com/bananaforge/bananabankforever")
            out.append("")
            out.append("Compat_Forever.lua")
            out.append("Lootline_Forever.lua")
        out.append(ln)
    return "\n".join(out) + "\n"


def main():
    os.makedirs(OUT, exist_ok=True)
    # alte erzeugte Dateien entfernen (von Hand gepflegte bleiben)
    for dirpath, dirnames, filenames in os.walk(OUT):
        for fn in filenames:
            rel = os.path.relpath(os.path.join(dirpath, fn), OUT)
            if rel in AUTHORED:
                continue
            os.remove(os.path.join(dirpath, fn))

    toc = open(os.path.join(SRC, "BananaLootline.toc"), encoding="latin-1").read()
    open(os.path.join(OUT, "BananaLootline.toc"), "w", encoding="latin-1", newline="\n").write(port_toc(toc))

    used = {k: [0] * len(v) for k, v in PATCHES.items()}
    lua_files = []
    for ln in toc.splitlines():
        ln = ln.strip()
        if not ln or ln.startswith("#"):
            continue
        rel = ln.replace("\\", "/")
        lua_files.append(rel)

    for rel in lua_files:
        name = os.path.basename(rel)
        dst = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        if name in SHARED and rel == name:
            shutil.copyfile(SHARED[name], dst)
            continue
        text = open(os.path.join(SRC, rel), encoding="latin-1").read()
        if not rel.startswith("Data/") and name != "Locale.lua":
            text = apply_rules(text)
        for i, (old, new) in enumerate(PATCHES.get(name, [])):
            c = text.count(old)
            if c != 1:
                sys.exit("PATCH passt %d-mal statt einmal in %s:\n%s" % (c, name, old))
            text = text.replace(old, new)
            used[name][i] += 1
        open(dst, "w", encoding="latin-1", newline="\n").write(text)

    for k, v in used.items():
        if k not in [os.path.basename(f) for f in lua_files]:
            sys.exit("PATCH fuer unbekannte Datei: " + k)

    # Compat_Forever.lua: immer die Fassung aus BananaBank/ (die zuerst geladene Kopie gilt, alle muessen gleich sein)
    shutil.copyfile(SHARED["Compat_Forever.lua"], os.path.join(OUT, "Compat_Forever.lua"))
    if not os.path.isfile(os.path.join(OUT, "Lootline_Forever.lua")):
        sys.exit("Lootline_Forever.lua fehlt im Zielordner")

    for d in COPY_DIRS:
        s = os.path.join(SRC, d)
        if os.path.isdir(s):
            shutil.copytree(s, os.path.join(OUT, d), dirs_exist_ok=True)
    for f in COPY_FILES:
        s = os.path.join(SRC, f)
        if os.path.isfile(s):
            shutil.copyfile(s, os.path.join(OUT, f))

    # Parse-Tests: Lua 5.1 (Forever) und, wenn vorhanden, Lua 5.0 (1.12)
    all_lua = ["Compat_Forever.lua", "Lootline_Forever.lua"] + lua_files
    for exe in [os.environ.get("LUAC51", "luac5.1"), os.environ.get("LUAC50")]:
        if not exe:
            continue
        for rel in all_lua:
            r = subprocess.run([exe, "-p", os.path.join(OUT, rel)], capture_output=True, text=True)
            if r.returncode != 0:
                sys.exit("Parse-Fehler (%s): %s\n%s" % (exe, rel, r.stderr))
        print("Parse-Test ok:", exe, len(all_lua), "Dateien")
    print("BananaLootline nach", OUT, "portiert:", len(lua_files), "Lua-Dateien aus der .toc")


if __name__ == "__main__":
    main()
