#!/usr/bin/env python3
"""
Erzeugt den Forever-Ordner BananaGuild/ aus einem Checkout des 1.12er BananaGuild.

    python3 tools/port_bananaguild.py <Pfad zum BananaGuild-Checkout> [Zielordner]

* Die Quelle (1.12er Repo) wird NIE veraendert.
* Zielordner (Standard: BananaGuild/ neben diesem tools/-Ordner). Von Hand gepflegte Dateien dort bleiben unberuehrt:
  Compat_Forever.lua, Guild_Forever.lua.
* Alle uebrigen .lua-Dateien werden aus der Quelle neu geschrieben, nach festen Regeln:
    CreateFrame -> BBCreateFrame, getglobal -> BBGetGlobal, string.gfind -> BBgfind, GetGuildRosterInfo -> BBGuildRosterInfo
  plus ein paar gezielte Aenderungen (PATCHES). Jede Aenderung muss GENAU EINMAL passen; sonst bricht das Skript ab
  (damit eine neue BananaGuild-Version nicht still ohne Forever-Anpassung durchrutscht).
* Danach wird jede Datei mit dem Lua-5.0-Compiler geprueft, wenn LUAC50 gesetzt ist (Pfad zu luac 5.0.3).
"""
import os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else None
OUT = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else os.path.join(HERE, "..", "BananaGuild")
OUT = os.path.abspath(OUT)
if not SRC or not os.path.isdir(SRC):
    sys.exit(__doc__)

AUTHORED = {"Compat_Forever.lua", "Guild_Forever.lua"}

# ---------------------------------------------------------------- Regeln fuer alle Dateien
# (Muster, Ersatz, Dateien, in denen NICHT ersetzt wird)
RULES = [
    (r"(?<![A-Za-z_])CreateFrame\(", "BBCreateFrame(", {"Locale.lua"}),
    (r"(?<![A-Za-z_])getglobal\(", "BBGetGlobal(", {"Locale.lua"}),
    (r"string\.gfind\(", "BBgfind(", {"Locale.lua"}),
    (r"(?<![A-Za-z_\"])GetGuildRosterInfo\b", "BBGuildRosterInfo", {"Locale.lua", "SelfTest.lua"}),
]

# ---------------------------------------------------------------- gezielte Aenderungen: Datei -> [(alt, neu)]
PATCHES = {}
def patch(fname, old, new):
    PATCHES.setdefault(fname, []).append((old, new))

# Core: Absendernamen von Addon-Nachrichten kommen in Forever bei fremden Realms als "Name-Realm"
patch("Core.lua",
"""	if prefix ~= BG.PREFIX or not msg then return end
	if sender == BG.me then return end""",
"""	if prefix ~= BG.PREFIX or not msg then return end
	if BB_FOREVER and sender then sender = BG.NormName(sender) end   -- Forever: "Name-Realm" -> "Name"
	if sender == BG.me then return end""")

# Roster: das Einladen nicht durch Ersetzen der Blizzard-Funktion mitlesen (Taint), sondern per hooksecurefunc
patch("Roster.lua",
"""	if GuildInviteByName and not BG.hookedInvite then""",
"""	if BB_FOREVER then
		-- Forever: Blizzard-Funktionen nie ersetzen, nur mitlesen
		if hooksecurefunc and C_GuildInfo and C_GuildInfo.Invite and not BG.hookedInvite then
			BG.hookedInvite = true
			hooksecurefunc(C_GuildInfo, "Invite", function(name)
				if name and name ~= "" and not BG.inInviteWrapper then
					BG.pendingInvites = BG.pendingInvites or {}
					local n = BG.NormName(name)
					local old = BG.pendingInvites[n]
					if not old or time() - (old.at or 0) > 60 then
						BG.pendingInvites[n] = { by = UnitName("player"), at = time() }
						BG.Send("I", n, UnitName("player"))
						BG.AddLog("invite", UnitName("player"), n)
					end
				end
			end)
		end
	elseif GuildInviteByName and not BG.hookedInvite then""")

# Recruit: Rechtsklick-Menue "In Gilde einladen": Forever hat ein neues Menue-System (Menu.ModifyMenu), UnitPopup-Tabellen gibt es nicht
patch("Recruit.lua",
"""BG.OnInit(function()
	if not UnitPopupButtons or not UnitPopupMenus then return end""",
"""BG.OnInit(function()
	if BB_FOREVER then
		-- Forever: Eintrag ueber das Menue-System anhaengen (kein Ersetzen von Blizzard-Funktionen)
		if Menu and Menu.ModifyMenu and not BG.hookedForeverMenu then
			BG.hookedForeverMenu = true
			local tags = { "MENU_UNIT_PLAYER", "MENU_UNIT_FRIEND", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER" }
			for t = 1, table.getn(tags) do
				pcall(Menu.ModifyMenu, tags[t], function(owner, root, ctx)
					if not BG.db or not BG.db.features.rightClickInvite then return end
					if CanGuildInvite and not CanGuildInvite() then return end
					local name = ctx and (ctx.name or (ctx.unit and UnitName(ctx.unit)))
					if not name or name == "" or name == BG.me then return end
					root:CreateButton(BG.T("menu_invite"), function() BG.Invite(BG.NormName(name)) end)
				end)
			end
		end
		return
	end
	if not UnitPopupButtons or not UnitPopupMenus then return end""")


# Recruit: Absender von Fluestern / Kanalnachrichten koennen in Forever "Name-Realm" heissen: fuer den Vergleich mit dem eigenen Namen
# und der Gildenliste wird der Realm abgeschnitten (angeschrieben wird weiter mit dem vollen Namen)
patch("Recruit.lua",
"""	if not db.features.whisperPopup or not sender or sender == BG.me then return end""",
"""	if not db.features.whisperPopup or not sender or (BB_FOREVER and BG.NormName(sender) or sender) == BG.me then return end""")
patch("Recruit.lua",
"""	if BG.Roster.IsMember(sender) then return end
	local seen = Recruit.whisperSeen[sender]""",
"""	if BG.Roster.IsMember(BB_FOREVER and BG.NormName(sender) or sender) then return end
	local seen = Recruit.whisperSeen[sender]""")
patch("Recruit.lua",
"""	if not db.features.scanner or not msg or not author or author == BG.me then return end""",
"""	if not db.features.scanner or not msg or not author or (BB_FOREVER and BG.NormName(author) or author) == BG.me then return end""")
patch("Recruit.lua",
"""	if BG.Roster.IsMember(author) then return end
	local p = db.prospects[author]""",
"""	if BG.Roster.IsMember(BB_FOREVER and BG.NormName(author) or author) then return end
	local p = db.prospects[author]""")



# Recruit: in Forever kommen Kanal-Beitraege nur durch, wenn ein Klick/Tastendruck sie ausloest (Guild_Forever.lua prueft das und
# sendet den Beitrag beim naechsten Klick/Tastendruck mit; Rueckfall: Fenster mit Knopf). how: true = Klick, "hook" = mitgesendet, nil = automatisch
patch("Recruit.lua",
"""function Recruit.PostNow()
	local id, n, inst = Recruit.PickChannel()""",
"""-- sendet einen Beitrag, zaehlt ihn und laesst Guild_Forever.lua pruefen, ob er im Kanal ankommt
function Recruit.SendPost(msg, id, inst, how)
	if BG.SendChat(msg, "CHANNEL", id) then
		Recruit.lastPost = time()
		Recruit.posts = Recruit.posts + 1
		BG.db.stats.posts = BG.db.stats.posts + 1
		Recruit.lastChannelText = "/" .. id .. (inst and (" (" .. BG.T("rec_instance") .. ")") or "")
		if BBPostWatch then BBPostWatch.Start(msg, how) end
		return true
	end
	return false
end

-- Beitrag, der nicht automatisch gesendet werden darf: wartet auf den naechsten Klick/Tastendruck, sonst im Fenster auf einen Klick
function Recruit.ClickPost(msg, id, inst)
	if BG.db.foreverClickPost == "hook" and BBPostOnClick then
		BBPostOnClick.Queue(msg, id, inst)
		return true
	end
	BG.Popup.Push({
		type = "recruitpost", key = "recruitpost", defer = false, big = true,
		title = BG.T("fe_click_title"),
		body = msg,
		buttons = {
			{ text = BG.T("fe_click_post"), tip = msg, fn = function() Recruit.SendPost(msg, id, inst, true) end },
			{ text = BG.T("fe_click_later"), fn = function() end },
		},
	})
	return true
end

function Recruit.PostNow()
	local id, n, inst = Recruit.PickChannel()""")
patch("Recruit.lua",
"""	if BG.SendChat(msg, "CHANNEL", id) then
		Recruit.lastPost = time()
		Recruit.posts = Recruit.posts + 1
		BG.db.stats.posts = BG.db.stats.posts + 1
		Recruit.lastChannelText = "/" .. id .. (inst and (" (" .. BG.T("rec_instance") .. ")") or "")
		return true
	end
	return false
end""",
"""	if BB_FOREVER then
		if Recruit.manualPost then return Recruit.SendPost(msg, id, inst, true) end
		if BG.db.foreverClickPost then return Recruit.ClickPost(msg, id, inst) end
		return Recruit.SendPost(msg, id, inst, nil)
	end
	if BG.SendChat(msg, "CHANNEL", id) then
		Recruit.lastPost = time()
		Recruit.posts = Recruit.posts + 1
		BG.db.stats.posts = BG.db.stats.posts + 1
		Recruit.lastChannelText = "/" .. id .. (inst and (" (" .. BG.T("rec_instance") .. ")") or "")
		return true
	end
	return false
end""")

# UI: der Knopf "Jetzt einmal posten" ist ein Klick: darf direkt in den Kanal senden
patch("UI.lua",
"""		BG.Recruit.PostNow()
	end)""",
"""		BG.Recruit.manualPost = true
		BG.Recruit.PostNow()
		BG.Recruit.manualPost = nil
	end)""")


# Core: /bgd post = ein Beitrag sofort (ein Befehl aus dem Chat oder einem Makro/einer Taste ist ein Klick und darf in den Kanal senden)
patch("Core.lua",
"""	elseif cmd == "recruit" then""",
"""	elseif cmd == "post" and BB_FOREVER then
		BG.Recruit.manualPost = true
		BG.Recruit.PostNow()
		BG.Recruit.manualPost = nil
	elseif cmd == "recruit" then""")


# Core: /bgd scale <0.8-1.6> | reset (Fenster-Skalierung, nur Forever; der Wert steht in BananaGuildDB.uiScale)
patch("Core.lua",
"""	elseif cmd == "post" and BB_FOREVER then""",
"""	elseif cmd == "scale" then
		if not BB_FOREVER then BG.Print("scale: nur im Forever-Client")
		else
			local v = tonumber(rest)
			if string.lower(rest or "") == "reset" then BG.db.uiScale = nil BBApplyScale("BananaGuildDB")
			elseif v and v >= 0.8 and v <= 1.6 then BG.db.uiScale = v BBApplyScale("BananaGuildDB") end
			BG.Print("scale: " .. BBScaleValue("BananaGuildDB") .. " (0.8-1.6, reset)")
		end
	elseif cmd == "post" and BB_FOREVER then""")


# Promote: Rang aendern darf im Forever-Client nur mit einer Eingabe des Spielers laufen (Zeitgeber wird mit ADDON_ACTION_BLOCKED gesperrt).
# Der Zeitgeber ruft Tick() ohne Eingabe auf und wartet; Guild_Forever.lua ruft Tick(true) bei Klicks/Tasten auf.
patch("Promote.lua",
"""local function Tick()
	if not Promo.cur then""",
"""local function Tick(input)
	if not Promo.cur then""")
patch("Promote.lua",
"""		cur.wait = true
		cur.lastIdx = idx""",
"""		if BB_FOREVER and BBRankMacro then
			-- C_GuildInfo.Promote/Demote sind fuer Addons gesperrt (ADDON_ACTION_FORBIDDEN): ein sicherer Knopf fuehrt /gpromote bzw. /gdemote als Makro aus
			if not cur.macroAsked then
				cur.macroAsked = true
				-- ein Fenster fuer alle Schritte; je Rang ein Knopf, ein Klick = ein Rang (mehrere Zeilen in einem Makro fuehrt der Client nicht aus)
				BBRankMacro(cur.name, up, math.abs(cur.toIdx - idx), cur.to,
					function() cur.wait = true cur.macro = true cur.lastIdx = (BG.roster[cur.name] and BG.roster[cur.name].rankIndex or idx) cur.t0 = GetTime() cur.poll = GetTime() if GuildRoster then GuildRoster() end end,
					function() Done(cur, false, info.rank) end)
			end
			return
		end
		cur.wait = true
		cur.lastIdx = idx""")
patch("Promote.lua",
"""	else
		if idx ~= cur.lastIdx then""",
"""	else
		if cur.macro then
			if idx ~= cur.lastIdx then cur.wait = false cur.macro = nil if BBRankAdvance then BBRankAdvance() end Promo.Refresh()
			elseif GetTime() - cur.t0 > 10 then Done(cur, false, info.rank)
			elseif GetTime() - cur.poll >= 2 then cur.poll = GetTime() if GuildRoster then GuildRoster() end end
		elseif idx ~= cur.lastIdx then""")
patch("Promote.lua",
"""	BG.Ticker("promorun", 1, Tick)""",
"""	Promo.Tick = Tick
	BG.Ticker("promorun", 1, function() Tick() end)""")

patch("Promote.lua",
"""local function Done(cur, ok, rankNow)
	Promo.busy[cur.name] = nil""",
"""local function Done(cur, ok, rankNow)
	if BBRankClose then BBRankClose() end
	Promo.busy[cur.name] = nil""")

# SelfTest: der Eintrag im Rechtsklick-Menue wird in Forever ueber Menu.ModifyMenu gesetzt (nicht ueber UnitPopupButtons)
patch("SelfTest.lua",
"""	-- 11. chat menu
	if UnitPopupButtons and UnitPopupButtons["BG_GUILD_INVITE"] then""",
"""	-- 11. chat menu
	if BB_FOREVER then
		if BG.hookedForeverMenu then Add("OK", BG.T("st_menu"), "Menu.ModifyMenu") else Add("WARN", BG.T("st_menu"), BG.T("st_menu_bad")) end
	elseif UnitPopupButtons and UnitPopupButtons["BG_GUILD_INVITE"] then""")

# UI: Minimap-Knopf mit den Massen des Forever-Clients (wie in BananaBank)
patch("UI.lua",
"""	mm:ClearAllPoints()
	mm:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 52 - (80 * math.cos(a)), (80 * math.sin(a)) - 52)""",
"""	mm:ClearAllPoints()
	if BB_FOREVER and Minimap and Minimap.GetWidth then
		local r = Minimap:GetWidth() / 2 + 10
		mm:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
		return
	end
	mm:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 52 - (80 * math.cos(a)), (80 * math.sin(a)) - 52)""")
patch("UI.lua",
"""	icon:SetWidth(22)
	icon:SetHeight(22)
	icon:SetPoint("CENTER", mm, "CENTER", 0, 0)
	local border = mm:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\\\Minimap\\\\MiniMap-TrackingBorder")
	border:SetWidth(54)
	border:SetHeight(54)
	border:SetPoint("TOPLEFT", mm, "TOPLEFT", 0, 0)""",
"""	local border = mm:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\\\Minimap\\\\MiniMap-TrackingBorder")
	if BB_FOREVER then
		-- Forever: Rahmen 50x50, Symbol mittig im Ring (wie bei den anderen Minimap-Knoepfen)
		mm:SetWidth(31)
		mm:SetHeight(31)
		icon:SetWidth(19)
		icon:SetHeight(19)
		icon:SetPoint("TOPLEFT", mm, "TOPLEFT", 6, -6)
		border:SetWidth(50)
		border:SetHeight(50)
	else
		icon:SetWidth(22)
		icon:SetHeight(22)
		icon:SetPoint("CENTER", mm, "CENTER", 0, 0)
		border:SetWidth(54)
		border:SetHeight(54)
	end
	border:SetPoint("TOPLEFT", mm, "TOPLEFT", 0, 0)""")
patch("UI.lua",
"""		this:SetScript("OnUpdate", function()
			local xpos, ypos = GetCursorPosition()""",
"""		this:SetScript("OnUpdate", function()
			if BB_FOREVER then
				local mx, my = Minimap:GetCenter()
				local cx, cy = GetCursorPosition()
				local sc = Minimap:GetEffectiveScale()
				BG.db.minimap.angle = math.deg(math.atan2(cy / sc - my, cx / sc - mx))
				PlaceMinimap()
				return
			end
			local xpos, ypos = GetCursorPosition()""")

# Presence: das unsichtbare Welt-Ping-Zeichen aus dem Chat filtern, ohne ChatFrame_OnEvent zu ersetzen
patch("BananaPresence.lua",
"""if ChatFrame_OnEvent and not P.hooked then""",
"""if ChatFrame_AddMessageEventFilter and BB_FOREVER and not P.hooked then
	P.hooked = true
	ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL", function(frame, ev, msg)
		if issecretvalue and issecretvalue(msg) then return end
		if msg and string.sub(msg, 1, string.len(P.MARK)) == P.MARK then return true end
	end)
elseif ChatFrame_OnEvent and not P.hooked then""")

# Texte, die nur die Forever-Fassung braucht: werden ans Ende von Locale.lua gehaengt
APPEND = {
    "Locale.lua": """
-- Forever: Gildensuche per Klick
de.fe_click_title = "Gildensuche: Beitrag posten"
en.fe_click_title = "Guild search: post message"
de.fe_click_post = "Jetzt posten"
en.fe_click_post = "Post now"
de.fe_click_later = "Später"
en.fe_click_later = "Later"
de.fe_need_click = "Rang von %s: naechster Schritt wartet auf deinen Klick (irgendein BananaGuild-Knopf oder eine Taste)."
en.fe_need_click = "Rank of %s: next step waits for your click (any BananaGuild button or a key)."
de.fe_post_sent = "Beitrag gesendet"
en.fe_post_sent = "Post sent"
de.fe_post_blocked = "Beitrag wartet auf deinen naechsten Klick."
en.fe_post_blocked = "Post waits for your next click."
de.fe_hook_failed = "Beitrag kam beim Klick nicht an, ab jetzt Fenster mit Knopf (/bgfe auto = neu versuchen)."
en.fe_hook_failed = "Post did not arrive with the click, from now on a window with a button (/bgfe auto = try again)."
de.fe_post_missing = "Beitrag nicht im Kanal angekommen (/bgfe zeigt das Protokoll)."
en.fe_post_missing = "Post did not reach the channel (/bgfe shows the log)."
""",
}

# ---------------------------------------------------------------- .toc: Kopf wie im Original, dazu die Forever-Dateien
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sync_addons import make_toc, sync

def toc_version(folder):
    p = os.path.join(folder, "BananaGuild.toc")
    m = re.search(r"##\s*Version:\s*([\d.]+)", open(p, encoding="utf-8").read()) if os.path.exists(p) else None
    return tuple(int(x) for x in m.group(1).split(".") if x) if m else ()

def main():
    # BananaGuild wird seit 2.9.3 direkt in diesem Repo weiterentwickelt: neuere Fassung nie mit einer aelteren ueberschreiben
    if toc_version(OUT) > toc_version(SRC):
        sys.exit("Abbruch: der Zielordner ist neuer als die Quelle (%s > %s)" % (toc_version(OUT), toc_version(SRC)))
    os.makedirs(OUT, exist_ok=True)
    src_files = sorted(f for f in os.listdir(SRC) if f.endswith(".lua"))
    done, problems = [], []
    for f in src_files:
        if f in AUTHORED:
            continue
        text = open(os.path.join(SRC, f), encoding="utf-8").read()
        for pat, rep, skip in RULES:
            if f in skip:
                continue
            text = re.sub(pat, rep, text)
        for old, new in PATCHES.get(f, []):
            n = text.count(old)
            if n != 1:
                problems.append("%s: Patch passt %d mal (erwartet 1): %r" % (f, n, old[:70]))
                continue
            text = text.replace(old, new, 1)
        text += APPEND.get(f, "")
        open(os.path.join(OUT, f), "w", encoding="utf-8", newline="\n").write(text)
        done.append(f)
    for fname in PATCHES:
        if fname not in src_files:
            problems.append("%s: Datei fehlt in der Quelle, Patches nicht angewendet" % fname)
    if problems:
        print("FEHLER:\n  " + "\n  ".join(problems))
        sys.exit(1)

    # Media
    msrc, mdst = os.path.join(SRC, "Media"), os.path.join(OUT, "Media")
    if os.path.isdir(msrc):
        if os.path.isdir(mdst):
            shutil.rmtree(mdst)
        shutil.copytree(msrc, mdst)

    # .toc: gleiche Dateireihenfolge wie das Original, vorne die beiden Forever-Dateien
    toc = open(os.path.join(SRC, "BananaGuild.toc"), encoding="utf-8").read().splitlines()
    version = "?"
    files = []
    for line in toc:
        m = re.match(r"##\s*Version:\s*(\S+)", line)
        if m:
            version = m.group(1)
        if line.strip() and not line.startswith("##") and line.strip().endswith(".lua"):
            files.append(line.strip())
    order = ["Compat_Forever.lua", "Guild_Forever.lua"] + files
    for need in AUTHORED:
        if not os.path.exists(os.path.join(OUT, need)):
            print("WARNUNG: %s fehlt im Zielordner" % need)
    open(os.path.join(OUT, "BananaGuild.toc"), "wb").write(
        make_toc(open(os.path.join(SRC, "BananaGuild.toc"), "rb").read(), order[:2]))
    sync(os.path.dirname(os.path.abspath(OUT)), addons=["BananaGuild"])

    # Pruefung mit dem Lua-5.0-Compiler
    luac = os.environ.get("LUAC50")
    bad = []
    if luac:
        for f in sorted(os.listdir(OUT)):
            if f.endswith(".lua"):
                r = subprocess.run([luac, "-p", os.path.join(OUT, f)], capture_output=True, text=True)
                if r.returncode != 0:
                    bad.append(f + ": " + r.stderr.strip())
    print("BananaGuild %s: %d Dateien geschrieben, %d Patches angewendet." % (version, len(done), sum(len(v) for v in PATCHES.values())))
    if luac:
        print("Lua 5.0 Parse-Test:", "alle ok" if not bad else "FEHLER\n  " + "\n  ".join(bad))
    else:
        print("Hinweis: LUAC50 nicht gesetzt, kein Lua-5.0-Parse-Test.")
    if bad:
        sys.exit(1)

main()
