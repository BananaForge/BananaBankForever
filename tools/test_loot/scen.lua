dofile("load.lua")
local fails = 0
local function check(c, msg) if c then print("  ok   " .. msg) else print("  FAIL " .. msg) fails = fails + 1 end end
local function noerr(msg) check(table.getn and true, "") end
local function errs(tag)
  if table.getn(ERRORS) > 0 then for _, e in ipairs(ERRORS) do print("  ERR [" .. tag .. "] " .. e) end fails = fails + table.getn(ERRORS) ERRORS = {} end
end
local function safefire(ev, a, b, c, d)
  for name, f in pairs(FRAMES) do
    if f.__events[ev] and f.__scripts.OnEvent then
      local ok, e = xpcall(function() f.__scripts.OnEvent(f, ev, a, b, c, d) end, function(m) return m .. "\n" .. debug.traceback() end)
      if not ok then print("  EVENT-FEHLER " .. ev .. " in " .. tostring(name) .. ": " .. e) fails = fails + 1 end
    end
  end
end
local function call(label, fn, ...)
  local ok, e = xpcall(fn, function(m) return m .. "\n" .. debug.traceback() end, ...)
  if not ok then print("  CALL-FEHLER " .. label .. ": " .. e) fails = fails + 1 end
  return ok, e
end

print("-- Start")
GROUP.raid, GROUP.n = true, 6
safefire("ADDON_LOADED", "BananaLoot")
safefire("ADDON_LOADED", "BananaLootRaider")
safefire("PLAYER_LOGIN")
safefire("PLAYER_ENTERING_WORLD")
safefire("GROUP_ROSTER_UPDATE")
errs("start")
check(BananaLoot ~= nil and BananaLootRaider ~= nil, "Addons da")
check(PREFIXES["BananaLoot"], "Prefix BananaLoot angemeldet")
check(GetNumRaidMembers() == 6, "GetNumRaidMembers-Shim = 6")
check(BLNorm("Bob-Neptulon") == "Bob", "BLNorm")
local m, p, r = BLGetLootMethod()
check(m == "master" and r == 1, "BLGetLootMethod: master, Leiter -> raidID " .. tostring(r))

print("-- Raid und Beute")
call("StartRaid", function() BananaLoot:StartRaid("mc", "Molten Core") end)
errs("startraid")
local LINK1 = "|cffa335ee|Hitem:16922:0:0:0:0:0:0:0|h[Leggings of Transcendence]|h|r"
LOOT.items = { { link = LINK1, name = "Leggings of Transcendence", q = 4 } }
safefire("LOOT_OPENED")
errs("loot")
check(BananaLoot.lootWindowOpen == true, "Loot-Fenster erkannt")
check(next(BananaLoot.lootCounts or {}) ~= nil, "lootCounts gefuellt (Qualitaet/Slot-Reihenfolge)")

print("-- SR per Fluestern von Name-Realm")
local before = table.getn(SENTCHAT)
safefire("CHAT_MSG_WHISPER", "sr " .. LINK1, "Bob-Neptulon")
errs("whisper")
local reply
for i = before + 1, table.getn(SENTCHAT) do if SENTCHAT[i][2] == "WHISPER" then reply = SENTCHAT[i] end end
check(reply ~= nil, "Antwort-Fluestern gesendet")
if reply then print("     -> an " .. tostring(reply[3]) .. ": " .. string.sub(reply[1], 1, 90)) end

print("-- Roll")
before = table.getn(SENTCHAT)
local ab = table.getn(SENTADDON)
BananaLoot:SetRollSyncEnabled(true)
call("StartRoll", function() BananaLoot:StartRoll(16922) end)
errs("startroll")
local sawRaid
for i = before + 1, table.getn(SENTCHAT) do if SENTCHAT[i][2] == "RAID" or SENTCHAT[i][2] == "RAID_WARNING" then sawRaid = SENTCHAT[i] end end
check(sawRaid ~= nil, "Roll im Raid angekuendigt")
check(table.getn(SENTADDON) > ab, "Roll-Sync-Nachricht gesendet")
check(table.getn(SOUNDS) > 0, "Sound abgespielt (Zahl)")
safefire("CHAT_MSG_SYSTEM", "Bob rolls 77 (1-100)")
safefire("CHAT_MSG_SYSTEM", "Carla rolls 12 (1-100)")
errs("rolls")
if BananaLoot.activeRoll then print("     activeRoll running=" .. tostring(BananaLoot.activeRoll.running)) end
for i = 1, 400 do tick(1) end
errs("tick")
if TIMERS then for _, t in ipairs(TIMERS) do end end

print("-- Vergabe (GiveMasterLoot)")
call("Award", function() BananaLoot:AwardItem(16922, "Bob") end)
errs("award")
check(LOOT.given ~= nil, "GiveMasterLoot aufgerufen: " .. (LOOT.given and (LOOT.given[1] .. "," .. LOOT.given[2]) or "nein"))

print("-- Raider empfaengt Roll-Sync")
local relayed = 0
for i = 1, table.getn(SENTADDON) do
  local a = SENTADDON[i]
  if a[1] == "BananaLoot" then safefire("CHAT_MSG_ADDON", a[1], a[2], a[3], "Lumi-Realm") relayed = relayed + 1 end
end
check(relayed > 0, "Nachrichten an Raider weitergereicht: " .. relayed)
for i = 1, table.getn(SENTADDON) do print("     addon: " .. SENTADDON[i][3] .. " " .. string.sub(SENTADDON[i][2], 1, 60)) end
safefire("CHAT_MSG_ADDON", "BananaLoot", "RS~16922~30~0", "RAID", "Bob-Neptulon")
errs("raider-sync")
for i = 1, 5 do tick(1) end

print("-- LFM / Kanal-Beitrag")
BananaLoot:SetLFMText("LF2M MC alle Klassen")
local cb = table.getn(SENTCHAT)
call("StartLFM", function() BananaLoot:StartLFM() end)
check(table.getn(SENTCHAT) == cb + 1 and SENTCHAT[cb + 1][2] == "CHANNEL", "Klick-Start sendet direkt in den Kanal")
safefire("CHAT_MSG_CHANNEL", "LF2M MC alle Klassen", "Lumi-Realm")      -- Echo
for i = 1, 6 do tick(1) end
check(BLChannelPost.pending == nil and BananaLoot_DB.foreverChannelMode == nil, "Echo da: kein Klick-Modus")
-- Zeitgeber-Beitrag ohne Echo
cb = table.getn(SENTCHAT)
tick(3600)
check(table.getn(SENTCHAT) == cb + 1, "Zeitgeber sendet (wird blockiert)")
for i = 1, 8 do tick(1) end
check(BananaLoot_DB.foreverChannelMode == "hook" and BLChannelPost.want ~= nil, "ohne Echo: Klick-Modus, Beitrag wartet")
cb = table.getn(SENTCHAT)
for _, f in pairs(FRAMES) do end
local wf = WorldFrame.__scripts.OnMouseDown
check(wf ~= nil, "WorldFrame OnMouseDown eingehaengt")
if wf then wf(WorldFrame) end
check(table.getn(SENTCHAT) == cb + 1 and BLChannelPost.fired == 1, "Klick sendet den wartenden Beitrag mit")
safefire("CHAT_MSG_CHANNEL", "LF2M MC alle Klassen", "Lumi")
errs("lfm")
print("-- Popup")
local accepted
BLPopupDialogs["TEST_X"] = { text = "Wirklich %s?", button1 = "Ja", button2 = "Nein", OnAccept = function(d) accepted = d end, timeout = 0, hideOnEscape = true }
local dlg = BLPopupShow("TEST_X", "alles", nil, "daten")
check(dlg and dlg.__shown, "Dialog sichtbar")
dlg.b1.__scripts.OnClick(dlg.b1)
check(accepted == "daten", "OnAccept mit data")
call("wipe-popup", function() BLPopupShow("BANANALOOT_CONFIRM_WIPE") end)
errs("popup")

print("-- Diagnose")
call("blfe", function() SlashCmdList["BLFE"]("") end)
errs("blfe")
check(FRAMES["BananaForeverErrEdit"] and string.find(FRAMES["BananaForeverErrEdit"].__text, "Diagnose"), "/blfe schreibt Text")
if FRAMES["BananaForeverErrEdit"] then print(string.sub(FRAMES["BananaForeverErrEdit"].__text, 1, 1800)) end

print(fails == 0 and "== ALLE OK" or ("== FEHLER: " .. fails))
