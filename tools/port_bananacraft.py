#!/usr/bin/env python3
"""
Erzeugt den Forever-Ordner BananaCraft/ aus einem Checkout des 1.12er BananaCraft.

    python3 tools/port_bananacraft.py <Pfad zum BananaCraft-Checkout> [Zielordner]

* Die Quelle (1.12er Repo) wird NIE veraendert.
* Von Hand gepflegte Datei im Zielordner bleibt unberuehrt: BananaCraft_Forever.lua.
  Compat_Forever.lua wird aus ../BananaBank/ kopiert (alle Banana-Addons nutzen dieselbe Datei).
* Alle uebrigen .lua-Dateien werden aus der Quelle neu geschrieben, nach festen Regeln:
    CreateFrame -> BBCreateFrame, getglobal -> BBGetGlobal, string.gfind -> BBgfind, GetGuildRosterInfo -> BBGuildRosterInfo,
    UIDropDownMenu_SetText/SetWidth -> BCUIDDSetText/BCUIDDSetWidth (Argumentreihenfolge unterscheidet sich)
  plus gezielte Aenderungen (PATCHES). Jede Aenderung muss GENAU EINMAL passen; sonst bricht das Skript ab
  (damit eine neue BananaCraft-Version nicht still ohne Forever-Anpassung durchrutscht).
* Bilder (.tga) werden mitkopiert. Danach Lua-5.0-Parse-Test, wenn LUAC50 gesetzt ist.
"""
import os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else None
OUT = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else os.path.join(HERE, "..", "BananaCraft")
OUT = os.path.abspath(OUT)
if not SRC or not os.path.isdir(SRC):
    sys.exit(__doc__)

AUTHORED = {"BananaCraft_Forever.lua"}
DATA_FILES = {"BananaCraft_Catalog.lua", "BananaCraft_DeNames.lua", "BananaCraft_RecipeMaps.lua", "BananaCraft_Locale.lua"}

RULES = [
    (r"(?<![A-Za-z_])CreateFrame\(", "BBCreateFrame("),
    (r"(?<![A-Za-z_])getglobal\(", "BBGetGlobal("),
    (r"string\.gfind\(", "BBgfind("),
    (r"(?<![A-Za-z_\"])GetGuildRosterInfo\b", "BBGuildRosterInfo"),
    (r"(?<![A-Za-z_])UIDropDownMenu_SetText\(", "BCUIDDSetText("),
    (r"(?<![A-Za-z_])UIDropDownMenu_SetWidth\(", "BCUIDDSetWidth("),
]

PATCHES = {}
def patch(fname, old, new):
    PATCHES.setdefault(fname, []).append((old, new))

# Absender von Addon-Nachrichten kommen in Forever teils als "Name-Realm"
patch("BananaCraft.lua",
"""  -- Ignore own messages silently (BEFORE any debug output!)
  if sender == playerName() then""",
"""  if BB_FOREVER and sender then sender = string.gsub(sender, "%-.*$", "") end   -- Forever: "Name-Realm" -> "Name"
  -- Ignore own messages silently (BEFORE any debug output!)
  if sender == playerName() then""")

# Fluestern: Eingabezeile oeffnen (Forever: ChatFrameUtil/ChatFrame_OpenChat statt ChatFrameEditBox)
patch("BananaCraft.lua",
"""            local editbox = DEFAULT_CHAT_FRAME.editBox or ChatFrameEditBox
            if editbox then
              editbox:SetText("/w " .. (crafter.contact or crafter.player) .. " ")
              editbox:Show()
              editbox:SetFocus()
            end""",
"""            BCOpenWhisper(crafter.contact or crafter.player)""")

# Dropdown: in Forever bekommt func (self, arg1) und kein "this" -> Wert ueber arg1 reichen
patch("BananaCraft.lua",
"""      info.value = pname
      info.func = function()
        local pn = this.value""",
"""      info.value = pname
      info.arg1 = pname
      info.func = function(self, a1)
        local pn = BB_FOREVER and a1 or this.value""")

# Shift-Klick-Link ins Suchfeld: Forever hat keine ChatFrameEditBox, Blizzard-Funktionen nie ersetzen -> nur mitlesen
patch("BananaCraft.lua",
"""function BCRAFT_InstallLinkHook()
  if BCRAFT_LinkHooked or not ChatFrameEditBox then return end""",
"""function BCRAFT_InstallLinkHook()
  if BB_FOREVER then
    if BCRAFT_LinkHooked or not hooksecurefunc then return end
    BCRAFT_LinkHooked = true
    local function onLink(text)
      if issecretvalue and issecretvalue(text) then return end
      if searchHasLinkFocus() then
        local name = linkToSearchText(text)
        if name then BCRAFT_ActiveSearchBox:SetText(name) end
      end
    end
    pcall(hooksecurefunc, "ChatEdit_InsertLink", onLink)
    if ChatFrameUtil and ChatFrameUtil.InsertLink then pcall(hooksecurefunc, ChatFrameUtil, "InsertLink", onLink) end
    return
  end
  if BCRAFT_LinkHooked or not ChatFrameEditBox then return end""")

# Berufsfenster: in Forever feuert TRADE_SKILL_LIST_UPDATE, wenn die Rezeptliste geladen ist
patch("BananaCraft.lua",
"""eventFrame:RegisterEvent("CRAFT_SHOW")         -- Only scan when window OPENS""",
"""eventFrame:RegisterEvent("CRAFT_SHOW")         -- Only scan when window OPENS
if BB_FOREVER then eventFrame:RegisterEvent("TRADE_SKILL_LIST_UPDATE") end   -- Forever: Liste wird nach dem Oeffnen nachgeladen""")
patch("BananaCraft.lua",
"""  if event == "TRADE_SKILL_SHOW" then
    scheduleScan("tradeskill")""",
"""  if event == "TRADE_SKILL_SHOW" or (BB_FOREVER and event == "TRADE_SKILL_LIST_UPDATE") then
    scheduleScan("tradeskill")""")

# Minimap-Knopf mit den Massen des Forever-Clients (wie in BananaGuild/BananaBank)
patch("BananaCraft.lua",
"""    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(MINIMAP_ICON)
    icon:SetWidth(24)
    icon:SetHeight(24)
    icon:SetPoint("CENTER", b, "CENTER", 0, 1)
    b.icon = icon

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\\\Minimap\\\\MiniMap-TrackingBorder")
    border:SetWidth(56)
    border:SetHeight(56)
    border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)""",
"""    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(MINIMAP_ICON)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\\\Minimap\\\\MiniMap-TrackingBorder")
    if BB_FOREVER then
      -- Forever: Rahmen 50x50, Symbol 19x19 bei (6,-6)
      b:SetWidth(31)
      b:SetHeight(31)
      icon:SetWidth(19)
      icon:SetHeight(19)
      icon:SetPoint("TOPLEFT", b, "TOPLEFT", 6, -6)
      border:SetWidth(50)
      border:SetHeight(50)
    else
      icon:SetWidth(24)
      icon:SetHeight(24)
      icon:SetPoint("CENTER", b, "CENTER", 0, 1)
      border:SetWidth(56)
      border:SetHeight(56)
    end
    b.icon = icon
    border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)""")
patch("BananaCraft.lua",
"""  local radius = db.settings.minimapButtonRadius or 80
  b:ClearAllPoints()""",
"""  local radius = db.settings.minimapButtonRadius or 80
  if BB_FOREVER and Minimap and Minimap.GetWidth then radius = Minimap:GetWidth() / 2 + 10 end
  b:ClearAllPoints()""")

# Presence: das unsichtbare Welt-Ping-Zeichen aus dem Chat filtern, ohne ChatFrame_OnEvent zu ersetzen (wie BananaGuild)
patch("BananaPresence.lua",
"""if ChatFrame_OnEvent and not P.hooked then""",
"""if ChatFrame_AddMessageEventFilter and BB_FOREVER and not P.hooked then
	P.hooked = true
	ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL", function(frame, ev, msg)
		if issecretvalue and issecretvalue(msg) then return end
		if msg and string.sub(msg, 1, string.len(P.MARK)) == P.MARK then return true end
	end)
elseif ChatFrame_OnEvent and not P.hooked then""")

# Fenster-Skalierung (nur Forever): /bc scale 0.8-1.6 | reset. Gilt fuer die in Compat_Forever.lua (SCALED) eingetragenen Fenster.
patch("BananaCraft.lua",
"""  if cmd == "checkmats" then
    BCRAFT_CheckMaterials()
    return
  end
""",
"""  if cmd == "checkmats" then
    BCRAFT_CheckMaterials()
    return
  end
  if cmd == "scale" then
    -- Fenstergroesse (Standard 1.25), nur im Forever-Client
    if not (BB_FOREVER and BBApplyScale) then msg("scale: nur im Forever-Client") return end
    local _, _, arg = string.find(input, "^%S+%s+(%S+)")
    local v = arg and tonumber(arg)
    if arg and string.lower(arg) == "reset" then ensureDB().uiScale = nil BBApplyScale("BananaCraftDB")
    elseif v and v >= 0.8 and v <= 1.6 then ensureDB().uiScale = v BBApplyScale("BananaCraftDB") end
    msg("scale: " .. BBScaleValue("BananaCraftDB") .. " (0.8-1.6, reset)")
    return
  end
""")
patch("BananaCraft.lua",
"""    msg(BCRAFT_L.CMD_DEBUG)
""",
"""    msg(BCRAFT_L.CMD_DEBUG)
    if BB_FOREVER then msg("/bc scale 0.8-1.6 | reset - Fenstergroesse (nur Forever)") end
""")
# Fenster neben dem Katalog: Breite und Lage in Bildschirmeinheiten rechnen, weil Katalog und Detailfenster skaliert sind
patch("BananaCraft_Browser.lua",
"""  local w = win:GetWidth()
  win:ClearAllPoints()
  if type(screenW)""",
"""  local w = win:GetWidth()
  if BB_FOREVER and type(fl) == "number" and type(fr) == "number" and type(w) == "number" then
    local fs = f:GetScale() or 1
    fl, fr = fl * fs, fr * fs
    w = w * (win:GetScale() or 1)
  end
  win:ClearAllPoints()
  if type(screenW)""")

TOC_HEAD = """## Interface: 16001
## Title: |cffffd100BananaCraft|r |cff66ccff(Forever)|r
## Title-deDE: |cffffd100BananaCraft|r |cff66ccff(Forever)|r
## Notes: Guild recipe catalog: professions, recipes, materials and crafters - version for the OctoWoW Forever client. In the 1.12 client the same folder works with Interface: 11200.
## Notes-deDE: Rezeptkatalog der Gilde: Berufe, Rezepte, Materialien und Crafter - Fassung fuer den OctoWoW-Forever-Client. Im 1.12er Client dieselbe Ordner-Kopie mit Interface 11200 nutzbar.
## Author: Lumihunt
## Version: {version}
## SavedVariables: BananaCraftDB
## X-Website: https://github.com/bananaforge/bananabankforever
"""

def main():
    os.makedirs(OUT, exist_ok=True)
    src_files = sorted(f for f in os.listdir(SRC) if f.endswith(".lua"))
    done, problems = [], []
    for f in src_files:
        if f in AUTHORED:
            continue
        text = open(os.path.join(SRC, f), encoding="utf-8").read()
        if f not in DATA_FILES:
            for pat, rep in RULES:
                text = re.sub(pat, rep, text)
        for old, new in PATCHES.get(f, []):
            n = text.count(old)
            if n != 1:
                problems.append("%s: Patch passt %d mal (erwartet 1): %r" % (f, n, old[:70]))
                continue
            text = text.replace(old, new, 1)
        open(os.path.join(OUT, f), "w", encoding="utf-8", newline="\n").write(text)
        done.append(f)
    for fname in PATCHES:
        if fname not in src_files:
            problems.append("%s: Datei fehlt in der Quelle, Patches nicht angewendet" % fname)
    if problems:
        print("FEHLER:\n  " + "\n  ".join(problems))
        sys.exit(1)

    # gemeinsame Kompatibilitaetsschicht aus dem BananaBank-Ordner dieses Repos
    shutil.copyfile(os.path.join(HERE, "..", "BananaBank", "Compat_Forever.lua"), os.path.join(OUT, "Compat_Forever.lua"))
    # Bilder
    for f in sorted(os.listdir(SRC)):
        if f.lower().endswith((".tga", ".blp", ".png")):
            shutil.copyfile(os.path.join(SRC, f), os.path.join(OUT, f))

    toc = open(os.path.join(SRC, "BananaCraft.toc"), encoding="utf-8").read().splitlines()
    version = "?"
    files = []
    for line in toc:
        m = re.match(r"##\s*Version:\s*(\S+)", line)
        if m:
            version = m.group(1)
        if line.strip() and not line.startswith("##") and line.strip().endswith(".lua"):
            files.append(line.strip())
    order = ["Compat_Forever.lua", "BananaCraft_Forever.lua"] + files
    if not os.path.exists(os.path.join(OUT, "BananaCraft_Forever.lua")):
        print("WARNUNG: BananaCraft_Forever.lua fehlt im Zielordner")
    open(os.path.join(OUT, "BananaCraft.toc"), "w", encoding="utf-8", newline="\n").write(
        TOC_HEAD.format(version=version) + "\n" + "\n".join(order) + "\n")

    luac = os.environ.get("LUAC50")
    bad = []
    if luac:
        for f in sorted(os.listdir(OUT)):
            if f.endswith(".lua"):
                r = subprocess.run([luac, "-p", os.path.join(OUT, f)], capture_output=True, text=True)
                if r.returncode != 0:
                    bad.append(f + ": " + r.stderr.strip())
    print("BananaCraft %s: %d Dateien geschrieben, %d Patches angewendet." % (version, len(done), sum(len(v) for v in PATCHES.values())))
    if luac:
        print("Lua 5.0 Parse-Test:", "alle ok" if not bad else "FEHLER\n  " + "\n  ".join(bad))
    else:
        print("Hinweis: LUAC50 nicht gesetzt, kein Lua-5.0-Parse-Test.")
    if bad:
        sys.exit(1)

main()
