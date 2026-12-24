-- BananaGuild: Forever-Teil der Kompatibilitaetsschicht (Gilden-Funktionen, /who, Raid-Gruppe) und Diagnose /bgfe.
-- Steht in der .toc direkt hinter Compat_Forever.lua. Im 1.12er Client macht die Datei nur Durchreicher.
-- Regeln wie in Compat_Forever.lua: nur FEHLENDE Namen anlegen, nie vorhandene Blizzard-Funktionen ersetzen (Taint).

local G = _G or getfenv(0)

-- ---------------------------------------------------------------- 1.12er Client: Durchreicher
if not G.C_ChatInfo then
  G.BBGuildRosterInfo = G.GetGuildRosterInfo
  return
end

local function flog(s) if G.BBFLog then G.BBFLog(s) end end
local function shim(name, fn)
  if rawget(G, name) == nil then G[name] = fn end
end
-- eine Funktion unter einem Namen suchen: global, dann C_GuildInfo / C_FriendList
local function viaC(tbl, fname)
  local t = G[tbl]
  if type(t) == "table" and type(t[fname]) == "function" then return t[fname] end
  return nil
end

-- ---------------------------------------------------------------- Gildenliste
-- Forever liefert die Namen mit "-Realm"; BananaGuild rechnet mit dem blossen Namen
function G.BBGuildRosterInfo(i)
  local name, rank, rankIndex, level, class, zone, note, officernote, online, status, classFile = G.GetGuildRosterInfo(i)
  if name then name = string.gsub(name, "%-.*$", "") end
  return name, rank, rankIndex, level, class, zone, note, officernote, online, status, classFile
end

-- ---------------------------------------------------------------- Chat senden (falls es die alte Funktion nicht mehr gibt)
do
  local scm = viaC("C_ChatInfo", "SendChatMessage")
  if scm then shim("SendChatMessage", function(msg, chatType, lang, target) return scm(msg, chatType, lang, target) end) end
end

-- ---------------------------------------------------------------- Einladen / Befoerdern / Entfernen
do
  local inv = viaC("C_GuildInfo", "Invite")
  if inv then shim("GuildInviteByName", function(name) return inv(name) end) end
  local unin = viaC("C_GuildInfo", "Uninvite")
  if unin then shim("GuildUninviteByName", function(name) return unin(name) end) end
  local prom = viaC("C_GuildInfo", "Promote")
  if prom then shim("GuildPromote", function(name) return prom(name) end) end
  local dem = viaC("C_GuildInfo", "Demote")
  if dem then shim("GuildDemote", function(name) return dem(name) end) end
  -- Rechte: erst das alte globale, sonst C_GuildInfo mit gleichem Namen
  local rights = { "CanGuildInvite", "CanGuildPromote", "CanGuildDemote", "CanGuildRemove", "CanEditPublicNote" }
  for i = 1, table.getn(rights) do
    local n = rights[i]
    local f = viaC("C_GuildInfo", n)
    if f then shim(n, function() return f() end) end
  end
end

-- Notiz eines Mitglieds: Forever kennt GuildRosterSetPublicNote(index, text) ggf. nicht mehr -> ueber die GUID
shim("GuildRosterSetPublicNote", function(index, text)
  local setNote = viaC("C_GuildInfo", "SetNote")
  if not setNote then return end
  local r = { G.GetGuildRosterInfo(index) }
  local guid = r[17]
  if guid then return setNote(guid, text, true) end
end)

-- ---------------------------------------------------------------- /who (Interessenten nachschlagen)
do
  local FL = G.C_FriendList
  if type(FL) == "table" then
    if FL.SendWho then shim("SendWho", function(q) return FL.SendWho(q) end) end
    if FL.SetWhoToUi then shim("SetWhoToUI", function(v) return FL.SetWhoToUi(v and v ~= 0 and true or false) end) end
    if FL.GetNumWhoResults then shim("GetNumWhoResults", function() local n = FL.GetNumWhoResults() return n end) end
    if FL.GetWhoInfo then
      -- 1.12: name, guild, level, race, class, zone; Forever: Tabelle
      shim("GetWhoInfo", function(i)
        local t = FL.GetWhoInfo(i)
        if type(t) ~= "table" then return nil end
        local name = t.fullName
        if name then name = string.gsub(name, "%-.*$", "") end
        return name, t.fullGuildName or "", t.level, t.raceStr, t.classStr, t.area
      end)
    end
  end
end

-- ---------------------------------------------------------------- Gruppe / Raid
shim("GetNumRaidMembers", function()
  if G.IsInRaid and G.IsInRaid() and G.GetNumGroupMembers then return G.GetNumGroupMembers() end
  return 0
end)
shim("GetNumPartyMembers", function()
  if G.IsInRaid and G.IsInRaid() then return 0 end
  if G.GetNumSubgroupMembers then return G.GetNumSubgroupMembers() end
  return 0
end)

-- ---------------------------------------------------------------- Addon-Liste (Ordnername finden, andere Banana-Addons erkennen)
do
  local A = G.C_AddOns
  if type(A) == "table" then
    if A.GetNumAddOns then shim("GetNumAddOns", function() return A.GetNumAddOns() end) end
    if A.GetAddOnInfo then shim("GetAddOnInfo", function(a) return A.GetAddOnInfo(a) end) end
  end
end

-- ---------------------------------------------------------------- Diagnose: /bgfe
local win, edit
local function showText(text)
  if not win then
    local ok, f = pcall(CreateFrame, "Frame", "BananaGuildForeverWin", UIParent, "BackdropTemplate")
    win = ok and f or CreateFrame("Frame", "BananaGuildForeverWin", UIParent)
    win:SetWidth(660) win:SetHeight(470) win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    win:SetFrameStrata("DIALOG") win:EnableMouse(true)
    if win.SetBackdrop then
      win:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
    end
    local okc, cb = pcall(CreateFrame, "Button", nil, win, "UIPanelCloseButton")
    if okc and cb then cb:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -4) end
    local oks, sc = pcall(CreateFrame, "ScrollFrame", "BananaGuildForeverScroll", win, "UIPanelScrollFrameTemplate")
    local parent = (oks and sc) or win
    if oks and sc then sc:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -34) sc:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -34, 18) end
    edit = CreateFrame("EditBox", "BananaGuildForeverEdit", parent)
    edit:SetMultiLine(true) edit:SetAutoFocus(false)
    if G.ChatFontNormal then edit:SetFontObject(G.ChatFontNormal) end
    edit:SetWidth(600) edit:SetHeight(420)
    if oks and sc then sc:SetScrollChild(edit) else edit:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -34) end
    edit:SetScript("OnEscapePressed", function() win:Hide() end)
  end
  local _, nl = string.gsub(text, "\n", "\n")
  edit:SetHeight(math.max(420, (nl + 2) * 14))
  edit:SetText(text)
  win:Show()
end

-- Lua 5.0 kennt kein "..." im Ausdruck: die Werte kommen als Tabelle { f() }
local function packed(t)
  local parts = {}
  local n = table.getn(t)
  for i = 1, math.min(n, 17) do
    local v = t[i]
    if type(v) == "string" then v = '"' .. string.sub(v, 1, 40) .. '"' end
    parts[i] = tostring(v)
  end
  return table.concat(parts, " | ")
end

local function exists(name)
  local f = G[name]
  if f == nil then return "FEHLT" end
  return "da (" .. type(f) .. ")"
end

local function report()
  local o = {}
  local function add(x) o[table.getn(o) + 1] = x end
  add("== BananaGuild Forever Diagnose " .. (date and date("%H:%M:%S") or "") .. " ==")
  if G.GetBuildInfo then add("Client: " .. packed({ G.GetBuildInfo() })) end
  add("BananaGuild geladen: " .. tostring(G.BananaGuild and G.BananaGuild.loaded) .. "  Version " .. tostring(G.BananaGuild and G.BananaGuild.version))
  add("Fehler in BananaGuild: " .. tostring(G.BananaGuild and G.BananaGuild.errors and table.getn(G.BananaGuild.errors) or "?"))
  if G.BananaGuild and G.BananaGuild.errors then
    for i = 1, math.min(table.getn(G.BananaGuild.errors), 8) do add("   " .. tostring(G.BananaGuild.errors[i])) end
  end
  add("")
  add("-- Gilde --")
  add("IsInGuild: " .. packed({ G.IsInGuild and G.IsInGuild() }))
  add("GetGuildInfo(player): " .. packed({ G.GetGuildInfo and G.GetGuildInfo("player") }))
  add("GetNumGuildMembers: " .. packed({ G.GetNumGuildMembers and G.GetNumGuildMembers() }))
  add("GuildControlGetNumRanks: " .. packed({ G.GuildControlGetNumRanks and G.GuildControlGetNumRanks() }))
  for i = 1, 3 do
    if G.GetGuildRosterInfo then
      local r = { G.GetGuildRosterInfo(i) }
      add("Roster " .. i .. " (roh): " .. packed(r))
      add("Roster " .. i .. " (BBGuildRosterInfo): " .. packed({ G.BBGuildRosterInfo(i) }))
    end
  end
  if G.GetGuildRosterLastOnline then add("GetGuildRosterLastOnline(1): " .. packed({ pcall(G.GetGuildRosterLastOnline, 1) })) end
  add("")
  add("-- Rechte (nur Ergebnis, keine Aktion) --")
  local rights = { "CanGuildInvite", "CanGuildPromote", "CanGuildDemote", "CanGuildRemove", "CanEditPublicNote" }
  for i = 1, table.getn(rights) do
    local f = G[rights[i]]
    add(rights[i] .. ": " .. (f and packed({ pcall(f) }) or "FEHLT"))
  end
  add("")
  add("-- Funktionen, die BananaGuild braucht --")
  local names = { "GuildInviteByName", "GuildUninviteByName", "GuildUninvite", "GuildPromote", "GuildDemote", "GuildPromoteByName",
    "GuildDemoteByName", "GuildRosterSetPublicNote", "GuildRoster", "SendAddonMessage", "SendChatMessage", "GetChannelName",
    "SendWho", "GetWhoInfo", "GetNumWhoResults", "SetWhoToUI", "GetNumRaidMembers", "GetRaidRosterInfo", "IsInInstance",
    "GetRealZoneText", "GetNumAddOns", "GetAddOnInfo", "GetAddOnMetadata", "IsAddOnLoaded", "hooksecurefunc", "PlaySoundFile",
    "issecretvalue", "BBCreateFrame", "BBGetGlobal", "BBgfind", "BBGuildRosterInfo" }
  for i = 1, table.getn(names) do add(names[i] .. ": " .. exists(names[i])) end
  add("C_GuildInfo: " .. exists("C_GuildInfo") .. "  C_FriendList: " .. exists("C_FriendList") .. "  C_ChatInfo: " .. exists("C_ChatInfo") .. "  Menu: " .. exists("Menu"))
  if type(G.C_GuildInfo) == "table" then
    local keys, n = {}, 0
    for k in pairs(G.C_GuildInfo) do n = n + 1 keys[n] = k end
    table.sort(keys)
    add("C_GuildInfo: " .. table.concat(keys, ", "))
  end
  add("")
  add("-- Addon-Nachrichten --")
  if G.C_ChatInfo and G.C_ChatInfo.IsAddonMessagePrefixRegistered then
    add("Prefix BGLD registriert: " .. packed({ pcall(G.C_ChatInfo.IsAddonMessagePrefixRegistered, "BGLD") }))
  end
  add("")
  add(G.BananaForever and G.BananaForever.Report and G.BananaForever.Report() or "(kein BananaForever-Fehlerbericht)")
  return table.concat(o, "\n")
end

G.SLASH_BGFE1 = "/bgfe"
G.SlashCmdList["BGFE"] = function(msg)
  showText(report())
end
flog("Guild_Forever.lua geladen")
