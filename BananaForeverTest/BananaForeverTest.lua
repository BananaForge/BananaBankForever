-- BananaForeverTest 0.1.0
-- Diagnose und Gilden-Kommunikationstest fuer den OctoWoW-Forever-Client.
-- Bewusst in der Schnittmenge von Lua 5.0 und 5.1 geschrieben (kein #, kein ...,
-- kein string.match), damit dieselbe Datei auch im 1.12er Client laeuft.
-- Der Test sendet NUR auf dem eigenen Prefix BBFT. BBNK (BananaBank) wird nur mitgelesen.

local G = _G or getfenv(0)
local VERSION = "0.1.2"
-- Forever: moderne API UND Interface-Nummer > 12000 (gleiche Erkennung wie Compat_Forever.lua)
local FOREVER = G.C_ChatInfo ~= nil
if FOREVER and type(G.GetBuildInfo) == "function" then
  local _, _, _, iface = G.GetBuildInfo()
  FOREVER = (tonumber(iface) or 0) > 12000
end
local CLIENT = FOREVER and "FOREVER" or "1.12"
local PFX, PFX_BB = "BBFT", "BBNK"

local logbuf, logn = {}, 0
local evc, evreg = {}, {}
local bbnk = {}

local function tlen(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function say(s) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[BBFT]|r " .. s) end end
local function stamp() return (date and date("%H:%M:%S")) or "" end
local function log(s)
  logn = logn + 1
  logbuf[logn] = stamp() .. " " .. s
  if logn > 400 then
    local nb = {}
    for i = 101, logn do nb[i - 100] = logbuf[i] end
    logbuf = nb
    logn = logn - 100
  end
end
local function floor(x) return math.floor(x) end
local function split(s, sep)
  local t, n, start = {}, 0, 1
  while true do
    local i = string.find(s, sep, start, true)
    if not i then n = n + 1 t[n] = string.sub(s, start) break end
    n = n + 1 t[n] = string.sub(s, start, i - 1)
    start = i + 1
  end
  return t, n
end
local function checksum(s)
  local sum = 0
  for i = 1, string.len(s) do sum = sum + string.byte(s, i) end
  return sum - floor(sum / 65521) * 65521
end
local function me() return (UnitName and UnitName("player")) or "?" end
local function isMe(sender)
  local m = me()
  return sender ~= nil and string.sub(sender, 1, string.len(m)) == m
         and (string.len(sender) == string.len(m) or string.sub(sender, string.len(m) + 1, string.len(m) + 1) == "-")
end

-- ---------------------------------------------------------------- Fenster
local win, edit
local function ensureWin()
  if win then return end
  local ok, f = pcall(CreateFrame, "Frame", "BananaForeverTestWin", UIParent, "BackdropTemplate")
  if not ok or not f then f = CreateFrame("Frame", "BananaForeverTestWin", UIParent) end
  win = f
  win:SetWidth(620) win:SetHeight(460)
  win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  if win.SetFrameStrata then win:SetFrameStrata("DIALOG") end
  if win.SetBackdrop then
    pcall(win.SetBackdrop, win, {
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 32, edgeSize = 32,
      insets = { left = 11, right = 12, top = 12, bottom = 11 } })
  end
  if win.EnableMouse then win:EnableMouse(true) end
  if win.SetMovable then win:SetMovable(true) end
  if win.RegisterForDrag then
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function() win:StartMoving() end)
    win:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
  end
  local okc, cb = pcall(CreateFrame, "Button", nil, win, "UIPanelCloseButton")
  if okc and cb then cb:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -4) end
  local oks, sc = pcall(CreateFrame, "ScrollFrame", "BananaForeverTestScroll", win, "UIPanelScrollFrameTemplate")
  local parent = win
  if oks and sc then
    sc:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -34)
    sc:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -34, 18)
    parent = sc
  end
  edit = CreateFrame("EditBox", "BananaForeverTestEdit", parent)
  edit:SetMultiLine(true)
  edit:SetAutoFocus(false)
  if G.ChatFontNormal then pcall(edit.SetFontObject, edit, G.ChatFontNormal) end
  edit:SetWidth(560) edit:SetHeight(400)
  if oks and sc then sc:SetScrollChild(edit) else edit:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -34) end
  edit:SetScript("OnEscapePressed", function() win:Hide() end)
  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", win, "TOPLEFT", 20, -14)
  title:SetText("BananaForeverTest " .. VERSION .. "  -  Strg+A, Strg+C zum Kopieren")
end
local function showText(text)
  local ok, err = pcall(ensureWin)
  if not ok then say("Fenster nicht moeglich: " .. tostring(err) .. " (Text steht im Chat/SavedVariables)") return false end
  local _, nl = string.gsub(text, "\n", "\n")
  edit:SetHeight(math.max(400, (nl + 2) * 14))
  edit:SetText(text)
  win:Show()
  return true
end

-- ---------------------------------------------------------------- Senden
local function send(prefix, msg, chan)
  chan = chan or "GUILD"
  local res = {}
  local sent = false
  if G.C_ChatInfo and G.C_ChatInfo.SendAddonMessage then
    local ok, a = pcall(G.C_ChatInfo.SendAddonMessage, prefix, msg, chan)
    res[1] = "C_ChatInfo.SendAddonMessage -> " .. tostring(ok) .. "," .. tostring(a)
    if ok then sent = true end
  end
  if not sent and G.SendAddonMessage then
    local ok, a = pcall(G.SendAddonMessage, prefix, msg, chan)
    res[table.getn and (table.getn(res) + 1) or (tlen(res) + 1)] = "SendAddonMessage -> " .. tostring(ok) .. "," .. tostring(a)
    if ok then sent = true end
  end
  local out = table.concat(res, " | ")
  log("SEND " .. prefix .. "/" .. chan .. " len=" .. string.len(msg) .. " : " .. out)
  return sent, out
end

local TESTGROUPS = { "~:,;/ ", "\195\132\195\164\195\150\195\182\195\156\195\188\195\159\226\130\172", "|", "\"'" }
local BASE = "abcdefghijklmnopqrstuvwxyz0123456789"

local function cmdSend(rest)
  local txt = rest ~= "" and rest or "hallo"
  local ok, out = send(PFX, "PING~" .. me() .. "~" .. floor(GetTime() * 1000) .. "~" .. CLIENT .. "~" .. txt)
  say("PING gesendet (" .. CLIENT .. "): " .. (ok and "ok" or "FEHLER") .. "  " .. out)
end
local function cmdLong(rest)
  local n = tonumber(rest) or 250
  local t = {}
  for i = 1, n do
    local idx = (i - 1) - floor((i - 1) / 36) * 36 + 1
    t[i] = string.sub(BASE, idx, idx)
  end
  local payload = table.concat(t, "")
  local msg = "LONG~" .. n .. "~" .. checksum(payload) .. "~" .. payload
  local ok, out = send(PFX, msg)
  say("LONG Nutzlast " .. n .. " (gesamt " .. string.len(msg) .. " Bytes): " .. (ok and "gesendet" or "FEHLER") .. "  " .. out)
end
local function cmdChars()
  for i = 1, 4 do
    local ok, out = send(PFX, "CHARS~" .. i .. "~" .. TESTGROUPS[i])
    say("CHARS " .. i .. ": " .. (ok and "gesendet" or "FEHLER") .. "  " .. out)
  end
end

-- ---------------------------------------------------------------- Empfang
local function onAddon(prefix, text, chan, sender)
  text = text or ""
  if prefix == PFX_BB then
    local rec = bbnk[sender or "?"]
    if not rec then
      rec = { n = 0, first = string.sub(text, 1, 70) }
      bbnk[sender or "?"] = rec
      say("BBNK (BananaBank) empfangen von " .. tostring(sender) .. " [" .. tostring(chan) .. "] len=" .. string.len(text))
    end
    rec.n = rec.n + 1
    rec.last = string.sub(text, 1, 70)
    rec.maxlen = math.max(rec.maxlen or 0, string.len(text))
    if rec.n <= 3 then log("BBNK von " .. tostring(sender) .. " len=" .. string.len(text) .. " : " .. string.sub(text, 1, 70)) end
    return
  end
  if prefix ~= PFX then return end
  local own = isMe(sender)
  local p = split(text, "~")
  local kind = p[1]
  if kind == "PING" then
    log("PING von " .. tostring(sender) .. " [" .. tostring(chan) .. "] client=" .. tostring(p[4]) .. " text=" .. tostring(p[5]))
    if own then say("PING: eigene Nachricht zurueckbekommen (Sender '" .. tostring(sender) .. "')") return end
    say("PING von " .. tostring(sender) .. " (" .. tostring(p[4]) .. ") kam an: '" .. tostring(p[5]) .. "'")
    if BananaForeverTestDB and BananaForeverTestDB.echo ~= false then
      send(PFX, "PONG~" .. me() .. "~" .. tostring(p[3]) .. "~" .. CLIENT)
    end
  elseif kind == "PONG" then
    if own then return end
    local t0 = tonumber(p[3])
    local rtt = t0 and (floor(GetTime() * 1000) - t0) or "?"
    log("PONG von " .. tostring(sender) .. " rtt=" .. tostring(rtt) .. "ms")
    say("PONG von " .. tostring(sender) .. " (" .. tostring(p[4]) .. "), Hin+Rueck " .. tostring(rtt) .. " ms")
  elseif kind == "LONG" then
    local n = tonumber(p[2]) or 0
    local payload = string.sub(text, string.len("LONG~" .. tostring(p[2]) .. "~" .. tostring(p[3]) .. "~") + 1)
    local okLen = string.len(payload) == n
    local okSum = tostring(checksum(payload)) == tostring(p[3])
    local m = "LONG von " .. tostring(sender) .. ": erwartet " .. n .. " Zeichen, bekommen " .. string.len(payload)
              .. " -> " .. ((okLen and okSum) and "OK" or ("FEHLER (laenge " .. tostring(okLen) .. ", pruefsumme " .. tostring(okSum) .. ")"))
    log(m) say(m)
  elseif kind == "CHARS" then
    local i = tonumber(p[2])
    local got = string.sub(text, string.len("CHARS~" .. tostring(p[2]) .. "~") + 1)
    local exp = i and TESTGROUPS[i]
    local m = "CHARS " .. tostring(i) .. " von " .. tostring(sender) .. ": " .. ((exp and got == exp) and "OK" or ("ABWEICHUNG, bekommen " .. string.len(got) .. " Bytes, erwartet " .. (exp and string.len(exp) or "?")))
    log(m) say(m)
  end
end

-- ---------------------------------------------------------------- Diagnose
local function sortedKeys(t)
  local k, n = {}, 0
  for key in pairs(t) do n = n + 1 k[n] = tostring(key) end
  table.sort(k)
  return k, n
end
local function resolve(path)
  local cur, start = G, 1
  while true do
    local dot = string.find(path, ".", start, true)
    local part = dot and string.sub(path, start, dot - 1) or string.sub(path, start)
    if type(cur) ~= "table" then return nil end
    cur = cur[part]
    if cur == nil then return nil end
    if not dot then return cur end
    start = dot + 1
  end
end

local PROBES = {
  "Allgemein", "_VERSION", "setfenv", "getfenv", "table.getn", "table.concat", "string.gfind", "string.gmatch",
  "string.match", "mod", "getglobal", "hooksecurefunc", "strsplit", "strfind", "tinsert", "date", "time", "GetTime",
  "GetBuildInfo", "GetLocale", "UnitName", "GetRealmName", "GetCVar", "GetScreenWidth", "GetScreenHeight",
  "Addon-Nachrichten", "SendAddonMessage", "RegisterAddonMessagePrefix", "C_ChatInfo", "C_ChatInfo.SendAddonMessage",
  "C_ChatInfo.RegisterAddonMessagePrefix", "C_ChatInfo.IsAddonMessagePrefixRegistered", "SendChatMessage", "JoinChannelByName",
  "Gilde", "IsInGuild", "GetGuildInfo", "GuildRoster", "C_GuildInfo", "C_GuildInfo.GuildRoster", "GetNumGuildMembers",
  "GetGuildRosterInfo", "GetGuildRosterMOTD", "GetGuildInfoText", "GuildControlGetRankName", "GuildControlGetNumRanks",
  "Taschen/Bank", "GetContainerNumSlots", "GetContainerItemInfo", "GetContainerItemLink", "PickupContainerItem",
  "UseContainerItem", "C_Container", "GetBagName", "GetNumBankSlots", "GetBankSlotCost", "BankFrame", "GetItemInfo",
  "C_Item", "GetItemCount",
  "Post", "SendMail", "GetInboxNumItems", "GetInboxHeaderInfo", "GetInboxItem", "GetInboxText", "TakeInboxItem",
  "TakeInboxMoney", "DeleteInboxItem", "ClickSendMailItemButton", "SetSendMailMoney", "SetSendMailCOD", "GetSendMailItem",
  "C_Mail", "MailFrame", "InboxFrame", "SendMailFrame", "SendMailNameEditBox", "SendMailSubjectEditBox", "SendMailBodyEditBox",
  "MailFrameTab1", "MailFrameTab2",
  "Auktionshaus", "QueryAuctionItems", "GetNumAuctionItems", "GetAuctionItemInfo", "GetAuctionItemLink", "C_AuctionHouse",
  "AuctionFrame", "PostAuction", "StartAuction",
  "Quests/Karte", "GetNumQuestLogEntries", "GetQuestLogTitle", "C_QuestLog", "C_Map", "GetNumSkillLines", "GetSkillLineInfo",
  "C_SkillInfo",
  "UI", "UIParent", "GameTooltip", "UIDropDownMenu_Initialize", "UIDropDownMenu_AddButton", "ToggleDropDownMenu",
  "UIDropDownMenu_SetText", "UIDropDownMenu_SetWidth", "CloseDropDownMenus", "FauxScrollFrame_Update",
  "FauxScrollFrame_GetOffset", "FauxScrollFrame_OnVerticalScroll", "StaticPopup_Show", "StaticPopupDialogs",
  "UISpecialFrames", "tinsert", "ChatFontNormal", "GameFontNormal", "GameFontHighlight", "GameFontNormalSmall",
  "PlaySound", "PlaySoundFile",
}
local TEMPLATES = {
  { "FauxScrollFrameTemplate", "ScrollFrame" }, { "UIPanelScrollFrameTemplate", "ScrollFrame" },
  { "UIDropDownMenuTemplate", "Frame" }, { "BackdropTemplate", "Frame" }, { "UIPanelButtonTemplate", "Button" },
  { "UIPanelCloseButton", "Button" }, { "InputBoxTemplate", "EditBox" }, { "UICheckButtonTemplate", "CheckButton" },
  { "OptionsCheckButtonTemplate", "CheckButton" }, { "ChatConfigCheckButtonTemplate", "CheckButton" },
  { "OptionsSliderTemplate", "Slider" }, { "GameTooltipTemplate", "GameTooltip" }, { "SecureActionButtonTemplate", "Button" },
  { "UIPanelScrollBarTemplate", "Slider" }, { "BasicFrameTemplate", "Frame" }, { "ButtonFrameTemplate", "Frame" },
}
local EVENTS = {
  "ADDON_LOADED", "VARIABLES_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "CHAT_MSG_ADDON", "CHAT_MSG_GUILD",
  "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE", "MAIL_SEND_SUCCESS",
  "MAIL_SEND_INFO_UPDATE", "MAIL_FAILED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED",
  "PLAYERBANKBAGSLOTS_CHANGED", "BAG_UPDATE", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_ITEM_LIST_UPDATE",
  "AUCTION_OWNED_LIST_UPDATE", "QUEST_LOG_UPDATE", "QUEST_COMPLETE", "UNIT_QUEST_LOG_CHANGED", "GET_ITEM_INFO_RECEIVED",
  "ITEM_DATA_LOAD_RESULT", "ITEM_LOCK_CHANGED", "MERCHANT_SHOW", "CHAT_MSG_SYSTEM", "TRADE_SHOW",
}

local function diagnose()
  local L = {}
  local function out(s) L[tlen(L) + 1] = s end
  out("== BananaForeverTest " .. VERSION .. " Diagnose " .. stamp() .. " ==")
  out("Client-Erkennung: " .. CLIENT .. "  (C_ChatInfo=" .. tostring(G.C_ChatInfo ~= nil) .. ", C_Map=" .. tostring(G.C_Map ~= nil) .. ")")
  out("Lua: " .. tostring(G._VERSION))
  if G.GetBuildInfo then
    local b = { pcall(G.GetBuildInfo) }
    out("GetBuildInfo: " .. tostring(b[2]) .. " | " .. tostring(b[3]) .. " | " .. tostring(b[4]) .. " | " .. tostring(b[5]) .. " | " .. tostring(b[6]))
  end
  out("Locale: " .. tostring(G.GetLocale and G.GetLocale()) .. "   Realm: " .. tostring(G.GetRealmName and G.GetRealmName())
      .. "   Spieler: " .. me())
  if G.UIParent then
    out("UIParent-Skalierung: " .. tostring(G.UIParent:GetScale()) .. "  uiScale-CVar: " .. tostring(G.GetCVar and G.GetCVar("uiScale"))
        .. "  Fenster: " .. tostring(G.GetScreenWidth and G.GetScreenWidth()) .. "x" .. tostring(G.GetScreenHeight and G.GetScreenHeight()))
  end
  out("")
  out("-- API-Pruefung (OK = vorhanden, -- = fehlt) --")
  for i = 1, tlen(PROBES) do
    local name = PROBES[i]
    local v = resolve(name)
    if string.find(name, "[%.%_]") == nil and string.upper(string.sub(name, 1, 1)) == string.sub(name, 1, 1) and v == nil
       and not string.find(name, "^[A-Z][A-Za-z]*[A-Z]") and string.find(name, "[/ ]") then
      out("")
      out("[" .. name .. "]")
    elseif v == nil and (name == "Allgemein" or name == "Addon-Nachrichten" or name == "Gilde" or name == "Taschen/Bank"
                         or name == "Post" or name == "Auktionshaus" or name == "Quests/Karte" or name == "UI") then
      out("")
      out("[" .. name .. "]")
    else
      out((v ~= nil and "OK " or "-- ") .. name .. (v ~= nil and ("  (" .. type(v) .. ")") or ""))
    end
  end
  out("")
  out("-- Namespace-Inhalte --")
  local spaces = { "C_ChatInfo", "C_GuildInfo", "C_Mail", "C_Container", "C_AuctionHouse", "C_Bank", "C_Item", "C_QuestLog", "C_SkillInfo" }
  for i = 1, tlen(spaces) do
    local t = G[spaces[i]]
    if type(t) == "table" then
      local k, n = sortedKeys(t)
      local s = {}
      for j = 1, math.min(n, 120) do s[j] = k[j] end
      out(spaces[i] .. " (" .. n .. "): " .. table.concat(s, ", "))
    else
      out(spaces[i] .. ": fehlt")
    end
  end
  out("")
  out("-- Globale Funktionen mit Mail/Bank/Auction/Guild im Namen --")
  local words = { "Mail", "Bank", "Auction", "Guild" }
  for w = 1, 4 do
    local list, n = {}, 0
    for key, val in pairs(G) do
      if type(key) == "string" and type(val) == "function" and string.find(key, words[w], 1, true) then
        n = n + 1 list[n] = key
      end
    end
    table.sort(list)
    local s = {}
    for j = 1, math.min(n, 150) do s[j] = list[j] end
    out(words[w] .. " (" .. n .. "): " .. table.concat(s, ", "))
  end
  out("")
  out("-- Frame-Templates (CreateFrame in pcall) --")
  for i = 1, tlen(TEMPLATES) do
    local ok, f = pcall(CreateFrame, TEMPLATES[i][2], nil, UIParent, TEMPLATES[i][1])
    if ok and f then
      out("OK " .. TEMPLATES[i][1])
      if f.Hide then f:Hide() end
    else
      out("-- " .. TEMPLATES[i][1] .. "  : " .. string.sub(tostring(f), 1, 90))
    end
  end
  local plain = CreateFrame("Frame", nil, UIParent)
  out("Frame:SetBackdrop ohne Template: " .. tostring(plain.SetBackdrop ~= nil))
  out("Frame:SetScript OnEvent mit self/ev-Parametern: " .. (FOREVER and "ja (moderne Parameter)" or "nein (this/arg1)"))
  out("")
  out("-- Ereignisse registrieren --")
  local bad, good = {}, {}
  for i = 1, tlen(EVENTS) do
    if evreg[EVENTS[i]] == true then good[tlen(good) + 1] = EVENTS[i] else bad[tlen(bad) + 1] = EVENTS[i] end
  end
  out("OK: " .. table.concat(good, ", "))
  out("unbekannt/Fehler: " .. (tlen(bad) > 0 and table.concat(bad, ", ") or "keine"))
  out("")
  out("-- Gilde --")
  if G.IsInGuild then out("IsInGuild: " .. tostring(G.IsInGuild())) end
  if G.C_GuildInfo and G.C_GuildInfo.GuildRoster then pcall(G.C_GuildInfo.GuildRoster)
  elseif G.GuildRoster then pcall(G.GuildRoster) end
  if G.GetNumGuildMembers then
    local r = { pcall(G.GetNumGuildMembers) }
    out("GetNumGuildMembers: " .. tostring(r[2]) .. ", " .. tostring(r[3]) .. ", " .. tostring(r[4]) .. "   (Roster kommt asynchron: bei 0 den Befehl nach ein paar Sekunden wiederholen)")
    if G.GetGuildRosterInfo and tonumber(r[2]) and tonumber(r[2]) > 0 then
      local g = { pcall(G.GetGuildRosterInfo, 1) }
      local types = {}
      for i = 2, tlen(g) + 1 do
        local v = g[i]
        local d = type(v)
        if d == "string" then d = "string(" .. string.len(v) .. ")" end
        types[i - 1] = d
      end
      out("GetGuildRosterInfo(1): " .. table.concat(types, ", "))
      out("   (alte Reihenfolge 1.12: Name,Rang,RangIdx,Level,Klasse,Zone,Notiz,Offiziersnotiz,online,status)")
    end
  end
  out("")
  out("-- Gilden-Addon-Nachrichten --")
  out("Registrierte Prefixe: " .. PFX .. ", " .. PFX_BB)
  local nb = 0
  for k, v in pairs(bbnk) do
    nb = nb + 1
    out("BBNK von " .. k .. ": " .. v.n .. " Nachrichten, laengste " .. tostring(v.maxlen) .. " Bytes, erste: " .. tostring(v.first))
  end
  if nb == 0 then out("Noch keine BBNK-Nachrichten von BananaBank-Spielern gesehen (im 1.12er Client muss BananaBank laufen).") end
  local cnt = {}
  for k, v in pairs(evc) do cnt[tlen(cnt) + 1] = k .. "=" .. v end
  table.sort(cnt)
  out("")
  out("-- Ereignis-Zaehler seit Login (Briefkasten/Bank/AH oeffnen, dann /bbft erneut) --")
  out(table.concat(cnt, ", "))
  return table.concat(L, "\n")
end

local function cmdDiag()
  local text = diagnose()
  BananaForeverTestDB = BananaForeverTestDB or {}
  BananaForeverTestDB.report = text
  BananaForeverTestDB.reportClient = CLIENT
  showText(text)
  say("Diagnose fertig (" .. CLIENT .. "). Text im Fenster, auch in SavedVariables gesichert.")
end
local function cmdLog()
  local t = {}
  for i = 1, logn do t[i] = logbuf[i] end
  showText("-- Log (" .. logn .. " Eintraege) --\n" .. table.concat(t, "\n"))
  BananaForeverTestDB = BananaForeverTestDB or {}
  BananaForeverTestDB.log = t
end

-- ---------------------------------------------------------------- Events
local function OnEvent(self, ev, a1, a2, a3, a4, a5)
  if ev == nil then ev = event a1, a2, a3, a4, a5 = arg1, arg2, arg3, arg4, arg5 end
  evc[ev] = (evc[ev] or 0) + 1
  if ev == "CHAT_MSG_ADDON" then
    onAddon(a1, a2, a3, a4)
  elseif ev == "PLAYER_ENTERING_WORLD" then
    if evc[ev] == 1 then
      say("geladen. Client erkannt: |cff00ff00" .. CLIENT .. "|r.  /bbft = Diagnose, /bbft send = Gilden-Ping, /bbft help")
    end
  elseif ev ~= "BAG_UPDATE" and ev ~= "CHAT_MSG_SYSTEM" and ev ~= "GUILD_ROSTER_UPDATE" and ev ~= "ITEM_LOCK_CHANGED" then
    if evc[ev] <= 3 then
      log("EVENT " .. ev .. " #" .. evc[ev] .. " args: " .. tostring(a1) .. ", " .. tostring(a2) .. ", " .. tostring(a3))
      if ev == "MAIL_SHOW" or ev == "BANKFRAME_OPENED" or ev == "AUCTION_HOUSE_SHOW" then say("Ereignis " .. ev .. " ausgeloest") end
    end
  end
end
local ef = CreateFrame("Frame", "BananaForeverTestFrame")
ef:SetScript("OnEvent", OnEvent)
for i = 1, tlen(EVENTS) do
  local ok = pcall(ef.RegisterEvent, ef, EVENTS[i])
  evreg[EVENTS[i]] = ok and true or false
end
if G.C_ChatInfo and G.C_ChatInfo.RegisterAddonMessagePrefix then
  pcall(G.C_ChatInfo.RegisterAddonMessagePrefix, PFX)
  pcall(G.C_ChatInfo.RegisterAddonMessagePrefix, PFX_BB)
elseif G.RegisterAddonMessagePrefix then
  pcall(G.RegisterAddonMessagePrefix, PFX)
  pcall(G.RegisterAddonMessagePrefix, PFX_BB)
end

-- Haken (nur Protokoll, keine Wirkung)
local hooks = { "SendMail", "TakeInboxItem", "TakeInboxMoney", "ClickSendMailItemButton", "PickupContainerItem", "UseContainerItem", "PostAuction", "StartAuction" }
for i = 1, tlen(hooks) do
  local n = hooks[i]
  local ok, err = pcall(function()
    if G.hooksecurefunc then
      G.hooksecurefunc(n, function() log("HOOK " .. n .. " aufgerufen") end)
    end
  end)
  evreg["hook:" .. n] = ok and true or false
end

SLASH_BBFT1 = "/bbft"
SlashCmdList["BBFT"] = function(msg)
  local _, _, cmd, rest = string.find(msg or "", "^(%S*)%s*(.*)$")
  cmd = string.lower(cmd or "")
  if cmd == "" or cmd == "diag" then cmdDiag()
  elseif cmd == "send" then cmdSend(rest)
  elseif cmd == "long" then cmdLong(rest)
  elseif cmd == "chars" then cmdChars()
  elseif cmd == "log" then cmdLog()
  elseif cmd == "clear" then logbuf, logn = {}, 0 evc = {} bbnk = {} say("Log, Zaehler und BBNK-Liste geleert")
  elseif cmd == "echo" then
    BananaForeverTestDB = BananaForeverTestDB or {}
    BananaForeverTestDB.echo = (rest ~= "off")
    say("Auto-Antwort PONG: " .. (BananaForeverTestDB.echo and "an" or "aus"))
  else
    say("/bbft  Diagnose (Fenster)   /bbft send [text]  Ping an Gilde   /bbft long [n]  lange Nachricht (Standard 250)")
    say("/bbft chars  Sonderzeichen-Test   /bbft log  Protokoll   /bbft clear   /bbft echo on|off  automatisch PONG")
  end
end
