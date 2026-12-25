-- BananaLootline: Forever-Teil der Kompatibilitaetsschicht und Diagnose /bllfe.
-- Steht in der .toc direkt hinter Compat_Forever.lua. Von Hand gepflegt (tools/port_bananalootline.py laesst die Datei stehen).
-- Regeln wie in Compat_Forever.lua: keine vorhandene Blizzard-Funktion ersetzen und kein globales Blizzard-Feld beschreiben (Taint).
-- Der Lootline-Code ruft deshalb eigene Namen mit Praefix BLL auf (BLLSlotInfo, BLLGetTalentTabInfo ...).
-- Im 1.12er Client sind das nur Durchreicher.

local G = _G or getfenv(0)

-- ---------------------------------------------------------------- 1.12er Client: Durchreicher
-- Forever-Client erkennen: moderne API UND Interface-Nummer > 12000 (ein 1.12er Client, der C_ChatInfo mitbringt, zaehlt nicht)
local function isForeverClient()
  if not G.C_ChatInfo then return false end
  if type(G.GetBuildInfo) ~= "function" then return true end
  local _, _, _, iface = G.GetBuildInfo()
  return (tonumber(iface) or 0) > 12000
end
if not isForeverClient() then
  G.BLLSlotInfo = G.GetInventorySlotInfo
  G.BLLGetNumTalentTabs = G.GetNumTalentTabs
  G.BLLGetTalentTabInfo = G.GetTalentTabInfo
  G.BLLGetNumFactions = G.GetNumFactions
  G.BLLGetFactionInfo = G.GetFactionInfo
  G.BLLGetNumAddOns = G.GetNumAddOns
  G.BLLGetAddOnInfo = G.GetAddOnInfo
  return
end

local function flog(s) if G.BBFLog then G.BBFLog("Lootline: " .. tostring(s)) end end

-- ---------------------------------------------------------------- Ausruestungsplaetze
-- Der moderne Client kennt nicht jeden alten Platznamen (RangedSlot, AmmoSlot): ein unbekannter Name wirft einen Fehler.
-- Dann gilt die feste Nummer aus 1.12.
local SLOT_IDS = {
  AmmoSlot = 0, HeadSlot = 1, NeckSlot = 2, ShoulderSlot = 3, ShirtSlot = 4, ChestSlot = 5, WaistSlot = 6,
  LegsSlot = 7, FeetSlot = 8, WristSlot = 9, HandsSlot = 10, Finger0Slot = 11, Finger1Slot = 12,
  Trinket0Slot = 13, Trinket1Slot = 14, BackSlot = 15, MainHandSlot = 16, SecondaryHandSlot = 17,
  RangedSlot = 18, TabardSlot = 19,
}
local slotFallback = {}
function G.BLLSlotInfo(name)
  if G.GetInventorySlotInfo then
    local ok, id, tex = pcall(G.GetInventorySlotInfo, name)
    if ok and id then return id, tex end
  end
  if not slotFallback[name] then
    slotFallback[name] = true
    flog("Platz " .. tostring(name) .. " unbekannt, feste Nummer " .. tostring(SLOT_IDS[name]))
  end
  return SLOT_IDS[name], nil
end

-- ---------------------------------------------------------------- Talente
-- 1.12: name, icon, pointsSpent. Neuere Clients stellen eine Nummer davor (id, name, beschreibung, icon, punkte ...).
-- Fehlt die Funktion ganz, bleibt der Name nil: die Lootline nimmt dann die Spezialisierung aus dem Menue.
if G.GetNumTalentTabs and G.GetTalentTabInfo then
  G.BLLGetNumTalentTabs = function()
    local ok, n = pcall(G.GetNumTalentTabs)
    return (ok and tonumber(n)) or 0
  end
  G.BLLGetTalentTabInfo = function(i)
    local ok, a, b, c, d, e = pcall(G.GetTalentTabInfo, i)
    if not ok then return nil end
    if type(a) == "number" and type(b) == "string" then
      -- id, name, beschreibung, icon, punkte
      return b, d, tonumber(e) or 0
    end
    return a, b, tonumber(c) or 0
  end
end

-- ---------------------------------------------------------------- Ruf
-- 1.12: name, beschreibung, stufe, ..., an 7. Stelle isHeader (so liest Candidates.lua). Neuer Client: C_Reputation, Tabelle.
if G.GetNumFactions and G.GetFactionInfo then
  G.BLLGetNumFactions = G.GetNumFactions
  G.BLLGetFactionInfo = G.GetFactionInfo
elseif G.C_Reputation and G.C_Reputation.GetNumFactions and G.C_Reputation.GetFactionDataByIndex then
  G.BLLGetNumFactions = function()
    local ok, n = pcall(G.C_Reputation.GetNumFactions)
    return (ok and tonumber(n)) or 0
  end
  G.BLLGetFactionInfo = function(i)
    local ok, d = pcall(G.C_Reputation.GetFactionDataByIndex, i)
    if not ok or type(d) ~= "table" then return nil end
    return d.name, d.description, d.reaction, d.currentReactionThreshold, d.nextReactionThreshold, d.currentStanding, d.isHeader
  end
end

-- ---------------------------------------------------------------- Addon-Liste (nur fuer /bll hooks)
-- 1.12: name, title, notes, enabled, loadable ...
do
  local A = G.C_AddOns
  if G.GetNumAddOns then G.BLLGetNumAddOns = G.GetNumAddOns
  elseif A and A.GetNumAddOns then G.BLLGetNumAddOns = function() return A.GetNumAddOns() end end
  if A and A.GetAddOnInfo then
    G.BLLGetAddOnInfo = function(i)
      local ok, name, title, notes, loadable, reason = pcall(A.GetAddOnInfo, i)
      if not ok then return nil end
      local enabled = loadable
      if A.GetAddOnEnableState then
        local ok2, st = pcall(A.GetAddOnEnableState, i, G.UnitName and G.UnitName("player"))
        if ok2 and st ~= nil then enabled = (tonumber(st) or 0) > 0 end
      end
      return name, title, notes, enabled, loadable, reason
    end
  elseif G.GetAddOnInfo then
    G.BLLGetAddOnInfo = G.GetAddOnInfo
  end
end

-- ---------------------------------------------------------------- Fehler sammeln
-- Die Fehlersammlung von Compat_Forever.lua (/bbfe) kennt nur BananaBank/BananaGuild. Wer zuerst geladen wurde,
-- dessen Kopie gilt; deshalb sammelt diese Datei die Lootline-Fehler selbst und legt sie zusaetzlich dort ab.
BananaLootlineForever = { errors = {}, version = "1.0.0" }
local LF = BananaLootlineForever
if G.seterrorhandler and G.geterrorhandler then
  local prev = G.geterrorhandler()
  G.seterrorhandler(function(msg)
    local s = tostring(msg or "")
    if string.find(s, "BananaLootline", 1, true) then
      local key = string.sub(s, 1, 300)
      local e = LF.errors[key]
      if e then e.n = e.n + 1 else LF.errors[key] = { n = 1, msg = s, t = G.date and G.date("%H:%M:%S") or "" } end
      local FE = G.BananaForever
      if FE and FE.errors and not FE.errors[key] then FE.errors[key] = LF.errors[key] end
    end
    if prev then return prev(msg) end
  end)
end

-- ---------------------------------------------------------------- Diagnose /bllfe
local function packed(t, maxn)
  local n = 0
  for k in pairs(t) do if type(k) == "number" and k > n then n = k end end
  local parts = {}
  for i = 1, math.min(n, maxn or 12) do
    local v = t[i]
    if type(v) == "string" then v = '"' .. string.sub(v, 1, 50) .. '"' else v = tostring(v) end
    parts[i] = v
  end
  return n .. " Werte: " .. table.concat(parts, " | ")
end
local function exists(name) return (G[name] ~= nil) and "ja" or "FEHLT" end

local function report()
  local o = {}
  local function add(x) o[table.getn(o) + 1] = x end
  local BLL = G.BananaLootline
  add("== BananaLootline Forever-Diagnose " .. (G.date and G.date("%Y-%m-%d %H:%M:%S") or "") .. " ==")
  if G.GetBuildInfo then add("Client: " .. packed({ G.GetBuildInfo() })) end
  add("Lootline " .. tostring(BLL and BLL.Version and BLL:Version()) .. ", Compat " .. tostring(G.BananaForever and G.BananaForever.version)
    .. ", Sprache " .. tostring(G.GetLocale and G.GetLocale()) .. ", geladen " .. tostring(BLL and BLL.initialized))
  if BLL and BLL.player then
    add("Figur: " .. tostring(BLL.player.class) .. " Stufe " .. tostring(BLL.player.level))
  end
  local n = 0
  for _, e in pairs(LF.errors) do
    n = n + 1
    if n <= 10 then add("Fehler [" .. e.t .. "] x" .. e.n .. ": " .. e.msg) end
  end
  add(n .. " verschiedene Lootline-Fehler")

  add("")
  add("-- Talente --")
  add("GetNumTalentTabs: " .. exists("GetNumTalentTabs") .. "  GetSpecialization: " .. exists("GetSpecialization"))
  if G.GetTalentTabInfo then
    for i = 1, 3 do add("roh " .. i .. ": " .. packed({ pcall(G.GetTalentTabInfo, i) })) end
  end
  if G.BLLGetTalentTabInfo then
    for i = 1, (G.BLLGetNumTalentTabs and G.BLLGetNumTalentTabs() or 0) do add("gelesen " .. i .. ": " .. packed({ G.BLLGetTalentTabInfo(i) })) end
  end
  if BLL and BLL.Weights and BLL.Weights.DetectSpec then
    local ok, s = pcall(BLL.Weights.DetectSpec, BLL.Weights)
    add("erkannte Spezialisierung: " .. tostring(ok and s or ("Fehler " .. tostring(s))))
  end

  add("")
  add("-- Ausruestung --")
  local slots = { "HeadSlot", "NeckSlot", "ShoulderSlot", "BackSlot", "ChestSlot", "WristSlot", "HandsSlot", "WaistSlot", "LegsSlot",
    "FeetSlot", "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot", "MainHandSlot", "SecondaryHandSlot", "RangedSlot" }
  local sample
  for i = 1, table.getn(slots) do
    local raw = G.GetInventorySlotInfo and { pcall(G.GetInventorySlotInfo, slots[i]) } or { "fehlt" }
    local id = G.BLLSlotInfo(slots[i])
    local link = id and G.GetInventoryItemLink and G.GetInventoryItemLink("player", id)
    if link and not sample then sample = link end
    add(slots[i] .. ": roh " .. tostring(raw[1]) .. "/" .. tostring(raw[2]) .. ", Nummer " .. tostring(id) .. ", " .. tostring(link and string.gsub(link, "|", "||") or "leer"))
  end
  if sample and BLL and BLL.Scanner then
    add("")
    add("-- Tooltip-Scan des ersten Gegenstands --")
    local ok, lines = pcall(BLL.Scanner.GetLines, BLL.Scanner, sample)
    if ok and type(lines) == "table" then
      for i = 1, math.min(table.getn(lines), 20) do
        local l = lines[i]
        if type(l) == "table" then l = tostring(l.left or l[1]) .. "  ||  " .. tostring(l.right or l[2] or "") end
        add("  " .. tostring(l))
      end
    else
      add("GetLines: " .. tostring(lines))
    end
    local ok2, stats = pcall(BLL.Scanner.GetStats, BLL.Scanner, sample)
    if ok2 and type(stats) == "table" then
      local parts = {}
      for k, v in pairs(stats) do parts[table.getn(parts) + 1] = tostring(k) .. "=" .. tostring(v) end
      table.sort(parts)
      add("Werte: " .. table.concat(parts, ", "))
    else
      add("GetStats: " .. tostring(stats))
    end
    add("GetItemInfo: " .. packed({ pcall(G.GetItemInfo, sample) }))
  end

  add("")
  add("-- Suche --")
  local C = BLL and BLL.Candidates
  if C and C.Diagnose then
    local ok, d = pcall(C.Diagnose, C)
    if ok and type(d) == "table" then
      local parts = {}
      for k, v in pairs(d) do
        if type(v) == "table" then v = tostring(v.msg or v.step or "{...}") end
        parts[table.getn(parts) + 1] = tostring(k) .. "=" .. tostring(v)
      end
      table.sort(parts)
      add(table.concat(parts, ", "))
    else
      add("Diagnose: " .. tostring(d))
    end
  end

  add("")
  add("-- Funktionen --")
  local names = { "GetItemInfo", "GetInventoryItemLink", "GetInventorySlotInfo", "GetContainerItemLink", "GetContainerNumSlots",
    "GetNumSkillLines", "GetSkillLineInfo", "GetNumFactions", "GetFactionInfo", "C_Reputation", "GetNumTrainerServices",
    "GetTrainerServiceInfo", "GetTrainerServiceDescription", "GetTrainerServiceTypeFilter", "GetNumQuestLogEntries",
    "UIDropDownMenu_AddButton", "ToggleDropDownMenu", "hooksecurefunc", "issecretvalue", "pfDB", "AtlasLoot" }
  for i = 1, table.getn(names) do add(names[i] .. ": " .. exists(names[i])) end
  if G.GetNumSkillLines then
    local ok, k = pcall(G.GetNumSkillLines)
    add("Fertigkeiten: " .. tostring(k))
    if ok and tonumber(k) then
      for i = 1, math.min(k, 4) do add("  " .. packed({ pcall(G.GetSkillLineInfo, i) }, 5)) end
    end
  end
  if G.BLLGetNumFactions then add("Fraktionen: " .. tostring(G.BLLGetNumFactions()) .. ", erste: " .. packed({ G.BLLGetFactionInfo(1) }, 7)) end
  add("")
  add(G.BananaForever and G.BananaForever.Report and G.BananaForever.Report() or "(kein BananaForever-Bericht)")
  return table.concat(o, "\n")
end
LF.Report = report

local win, edit
local function showText(text)
  if not win then
    win = G.BBCreateFrame("Frame", "BananaLootlineForeverWin", UIParent)
    win:SetWidth(660) win:SetHeight(470) win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    win:SetFrameStrata("DIALOG") win:EnableMouse(true) win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function() this:StartMoving() end)
    win:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
    win:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
    local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", win, "TOP", 0, -14)
    title:SetText("BananaLootline Forever - Strg+A, Strg+C")
    local cb = G.BBCreateFrame("Button", nil, win, "UIPanelCloseButton")
    cb:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -4)
    local sc = G.BBCreateFrame("ScrollFrame", "BananaLootlineForeverScroll", win, "UIPanelScrollFrameTemplate")
    sc:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -34)
    sc:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -34, 18)
    edit = G.BBCreateFrame("EditBox", "BananaLootlineForeverEdit", sc)
    edit:SetMultiLine(true) edit:SetAutoFocus(false)
    if G.ChatFontNormal then edit:SetFontObject(G.ChatFontNormal) end
    edit:SetWidth(600) edit:SetHeight(400)
    sc:SetScrollChild(edit)
    edit:SetScript("OnEscapePressed", function() win:Hide() end)
  end
  local _, nl = string.gsub(text, "\n", "\n")
  edit:SetHeight(math.max(400, (nl + 2) * 14))
  edit:SetText(text)
  win:Show()
  edit:HighlightText()
  edit:SetFocus()
end

G.SLASH_BLLFE1 = "/bllfe"
G.SlashCmdList["BLLFE"] = function(msg)
  if msg == "clear" then LF.errors = {} DEFAULT_CHAT_FRAME:AddMessage("BananaLootline: Fehlerliste geleert") return end
  local ok, text = pcall(report)
  if not ok then text = "Diagnose selbst fehlgeschlagen: " .. tostring(text) end
  showText(text)
end
flog("Lootline_Forever.lua geladen")
