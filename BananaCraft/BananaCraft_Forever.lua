-- BananaCraft: Forever-Teil der Kompatibilitaetsschicht (Berufsfenster, Fertigkeiten, Dropdowns, Fluestern) und Diagnose /bcfe.
-- Steht in der .toc direkt hinter Compat_Forever.lua. Im 1.12er Client macht die Datei nur Durchreicher.
-- Regeln wie in Compat_Forever.lua: nur FEHLENDE Namen anlegen, nie vorhandene Blizzard-Funktionen ersetzen (Taint).
--
-- Kernidee: BananaCraft liest Berufe mit den 1.12-Funktionen (GetNumTradeSkills, GetTradeSkillInfo, ...).
-- Gibt es sie im Forever-Client nicht, bauen die Shims unten sie aus C_TradeSkillUI nach. Die Scan-Logik selbst bleibt unveraendert.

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
  G.BBGuildRosterInfo = G.GetGuildRosterInfo
  G.BCUIDDSetText = function(text, frame) return G.UIDropDownMenu_SetText(text, frame) end
  G.BCUIDDSetWidth = function(width, frame) return G.UIDropDownMenu_SetWidth(width, frame) end
  G.BCOpenWhisper = function(name)
    local editbox = G.DEFAULT_CHAT_FRAME.editBox or G.ChatFrameEditBox
    if editbox then
      editbox:SetText("/w " .. name .. " ")
      editbox:Show()
      editbox:SetFocus()
    end
  end
  return
end

local function flog(s) if G.BBFLog then G.BBFLog("[BananaCraft] " .. tostring(s)) end end
local function shim(name, fn)
  if rawget(G, name) == nil then G[name] = fn end
end

pcall(C_ChatInfo.RegisterAddonMessagePrefix, "BCRAFT0")

-- ---------------------------------------------------------------- Gildenliste (Namen kommen mit "-Realm")
shim("BBGuildRosterInfo", function(i)
  local name, rank, rankIndex, level, class, zone, note, officernote, online, status, classFile = G.GetGuildRosterInfo(i)
  if name then name = string.gsub(name, "%-.*$", "") end
  return name, rank, rankIndex, level, class, zone, note, officernote, online, status, classFile
end)

-- ---------------------------------------------------------------- Dropdown-Menues
-- 1.12: UIDropDownMenu_SetText(text, frame) / SetWidth(width, frame); Forever: (frame, text) / (frame, width)
G.BCUIDDSetText = function(text, frame)
  if G.UIDropDownMenu_SetText then return G.UIDropDownMenu_SetText(frame, text) end
end
G.BCUIDDSetWidth = function(width, frame)
  if G.UIDropDownMenu_SetWidth then return G.UIDropDownMenu_SetWidth(frame, width) end
end

-- ---------------------------------------------------------------- Fluestern (Eingabezeile oeffnen)
G.BCOpenWhisper = function(name)
  local text = "/w " .. name .. " "
  if G.ChatFrameUtil and G.ChatFrameUtil.OpenChat then return G.ChatFrameUtil.OpenChat(text) end
  if G.ChatFrame_OpenChat then return G.ChatFrame_OpenChat(text) end
  local editbox = G.DEFAULT_CHAT_FRAME and G.DEFAULT_CHAT_FRAME.editBox
  if editbox then
    editbox:SetText(text)
    editbox:Show()
    editbox:SetFocus()
  end
end

-- ---------------------------------------------------------------- Berufsfenster: 1.12-Funktionen aus C_TradeSkillUI nachbauen
-- Nur wenn es die alten Funktionen nicht gibt. Die Liste wird bei jedem GetNumTradeSkills() neu gelesen; Einzelwerte werden je Lesung gemerkt.
local TS = { ids = {}, cache = {} }
G.BCFE_TS = TS

local function ctsu() local c = G.C_TradeSkillUI if type(c) == "table" then return c end end
local function try(fn, a, b, c)
  if type(fn) ~= "function" then return nil end
  local ok, r1, r2, r3, r4 = pcall(fn, a, b, c)
  if ok then return r1, r2, r3, r4 end
  return nil
end

local function profInfo()
  local C = ctsu()
  if not C then return nil end
  local info = try(C.GetBaseProfessionInfo)
  if type(info) == "table" and (info.professionName or info.parentProfessionName) then
    return info.professionName or info.parentProfessionName, info.skillLevel or 0, info.maxSkillLevel or 0
  end
  -- aeltere Form: skillLineID, name, rank, maxRank
  local id, name, rank, max = try(C.GetTradeSkillLine)
  if type(name) == "string" and name ~= "" then return name, rank or 0, max or 0 end
  return nil
end

local function itemName(itemID)
  if not itemID then return nil end
  local n = G.GetItemInfo and G.GetItemInfo(itemID)
  if n then return n end
  if G.C_Item then
    n = try(G.C_Item.GetItemNameByID, itemID)
    if n then return n end
    if G.C_Item.RequestLoadItemDataByID then pcall(G.C_Item.RequestLoadItemDataByID, itemID) end
  end
  return nil
end

local function recipeAt(i)
  local id = TS.ids[i]
  if not id then return nil end
  local r = TS.cache[id]
  if r then return r end
  local C = ctsu()
  if not C then return nil end
  local info = try(C.GetRecipeInfo, id) or {}
  r = { id = id, name = info.name, icon = nil, reagents = {} }
  r.link = try(C.GetRecipeItemLink, id)
  -- Reagenzien: neues Schema (GetRecipeSchematic), sonst die alte Einzelabfrage
  local schem = try(C.GetRecipeSchematic, id, false)
  if type(schem) == "table" and type(schem.reagentSlotSchematics) == "table" then
    for k = 1, table.getn(schem.reagentSlotSchematics) do
      local slot = schem.reagentSlotSchematics[k]
      local rg = slot and slot.reagents and slot.reagents[1]
      if rg and rg.itemID and slot.quantityRequired then
        table.insert(r.reagents, { name = itemName(rg.itemID) or ("Item " .. rg.itemID), count = slot.quantityRequired, itemID = rg.itemID })
      end
    end
    r.description = schem.description
  else
    local n = try(C.GetRecipeNumReagents, id) or 0
    for k = 1, n do
      local nm, _, cnt = try(C.GetRecipeReagentInfo, id, k)
      if nm and cnt then table.insert(r.reagents, { name = nm, count = cnt }) end
    end
  end
  if not r.description then r.description = try(C.GetRecipeDescription, id) end
  TS.cache[id] = r
  return r
end

if rawget(G, "GetNumTradeSkills") == nil then
  shim("GetTradeSkillLine", function()
    local name, rank, max = profInfo()
    if not name then return "UNKNOWN", 0, 0 end
    return name, rank, max
  end)
  shim("GetNumTradeSkills", function()
    local C = ctsu()
    TS.ids, TS.cache = {}, {}
    if not C then return 0 end
    local ids = try(C.GetAllRecipeIDs)
    if type(ids) ~= "table" then return 0 end
    for k = 1, table.getn(ids) do
      local info = try(C.GetRecipeInfo, ids[k])
      -- nur gelernte Rezepte (learned fehlt in manchen Staenden -> dann mitnehmen)
      if type(info) == "table" and info.name and info.learned ~= false then
        table.insert(TS.ids, ids[k])
      end
    end
    return table.getn(TS.ids)
  end)
  shim("GetTradeSkillInfo", function(i)
    local r = recipeAt(i)
    if not r or not r.name then return nil end
    return r.name, "optimal", 0, false
  end)
  shim("GetTradeSkillItemLink", function(i) local r = recipeAt(i) return r and r.link end)
  -- Symbole werden zwischen Spielern als 1.12-Pfad ausgetauscht; hier gibt es nur Dateinummern -> nichts speichern
  shim("GetTradeSkillIcon", function(i) return nil end)
  shim("GetTradeSkillNumReagents", function(i) local r = recipeAt(i) return r and table.getn(r.reagents) or 0 end)
  shim("GetTradeSkillReagentInfo", function(i, k)
    local r = recipeAt(i)
    local rg = r and r.reagents[k]
    if not rg then return nil end
    return rg.name, nil, rg.count, 0
  end)
  shim("GetTradeSkillDescription", function(i) local r = recipeAt(i) return r and r.description end)
end

-- ---------------------------------------------------------------- Fertigkeitslinien (Sammelberufe Bergbau/Kraeuterkunde)
local function professions()
  local out = {}
  if G.GetProfessions and G.GetProfessionInfo then
    local a, b, c, d, e, f = G.GetProfessions()
    local idx = { a, b, c, d, e, f }
    for k = 1, 6 do
      if idx[k] then
        local name, _, rank, maxRank = G.GetProfessionInfo(idx[k])
        if name then table.insert(out, { name = name, rank = rank or 0, max = maxRank or 0 }) end
      end
    end
  end
  return out
end
if rawget(G, "GetNumSkillLines") == nil then
  shim("GetNumSkillLines", function() return table.getn(professions()) end)
  shim("GetSkillLineInfo", function(i)
    local p = professions()[i]
    if not p then return nil end
    -- Name, Ueberschrift, aufgeklappt, Rang, Zusatz, Zusatz, Maximum
    return p.name, false, nil, p.rank, 0, 0, p.max
  end)
end

-- ---------------------------------------------------------------- Diagnose /bcfe
local function dump(v, depth, seen)
  depth = depth or 0
  if type(v) ~= "table" then return tostring(v) end
  if depth >= 2 then return "{...}" end
  local keys = {}
  for k in pairs(v) do table.insert(keys, tostring(k)) end
  table.sort(keys)
  local parts = {}
  for i = 1, table.getn(keys) do
    if i > 14 then table.insert(parts, "...") break end
    local val = v[keys[i]]
    if val == nil then val = v[tonumber(keys[i])] end
    table.insert(parts, keys[i] .. "=" .. dump(val, depth + 1))
  end
  return "{" .. table.concat(parts, ", ") .. "}"
end

local win, edit
local function showText(text)
  if not win then
    local ok, f = pcall(G.CreateFrame, "Frame", "BananaCraftForeverWin", G.UIParent, "BackdropTemplate")
    win = ok and f or G.CreateFrame("Frame", "BananaCraftForeverWin", G.UIParent)
    win:SetWidth(640) win:SetHeight(460)
    win:SetPoint("CENTER", G.UIParent, "CENTER", 0, 0)
    win:SetFrameStrata("DIALOG") win:EnableMouse(true)
    if win.SetBackdrop then
      win:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
    end
    local close = G.CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -4)
    local sc = G.CreateFrame("ScrollFrame", "BananaCraftForeverScroll", win, "UIPanelScrollFrameTemplate")
    sc:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -30)
    sc:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -34, 18)
    edit = G.CreateFrame("EditBox", "BananaCraftForeverEdit", sc)
    edit:SetMultiLine(true) edit:SetAutoFocus(false)
    edit:SetFontObject(G.ChatFontNormal)
    edit:SetWidth(580) edit:SetHeight(420)
    sc:SetScrollChild(edit)
    edit:SetScript("OnEscapePressed", function() win:Hide() end)
  end
  edit:SetText(text)
  win:Show()
end

local function report()
  local L = {}
  local function add(s) table.insert(L, s) end
  add("== BananaCraft Forever-Diagnose ==")
  add("Version BananaCraft: " .. tostring(G.BananaCraft_Version or (G.C_AddOns and G.C_AddOns.GetAddOnMetadata and G.C_AddOns.GetAddOnMetadata("BananaCraft", "Version"))))
  add("BananaCraftDB: " .. tostring(type(G.BananaCraftDB) == "table"))
  add("BananaBank geladen: " .. tostring(G.BananaBank ~= nil) .. ", GetStock: " .. tostring(G.BananaBank and G.BananaBank.GetStock ~= nil))
  add("")
  add("-- Berufsfenster --")
  local C = ctsu()
  add("C_TradeSkillUI: " .. tostring(C ~= nil))
  if C then
    local names = {}
    for k, v in pairs(C) do if type(v) == "function" then table.insert(names, k) end end
    table.sort(names)
    add("Funktionen (" .. table.getn(names) .. "): " .. table.concat(names, ", "))
    add("GetBaseProfessionInfo: " .. dump(try(C.GetBaseProfessionInfo)))
    add("GetTradeSkillLine: " .. dump({ try(C.GetTradeSkillLine) }))
    local ids = try(C.GetAllRecipeIDs)
    add("GetAllRecipeIDs: " .. (type(ids) == "table" and table.getn(ids) or "nil") .. " Eintraege")
    if type(ids) == "table" then
      for k = 1, 3 do
        if ids[k] then
          add("  Rezept " .. ids[k] .. ": " .. dump(try(C.GetRecipeInfo, ids[k])))
          add("  Link: " .. tostring(try(C.GetRecipeItemLink, ids[k])))
          add("  Schema: " .. dump(try(C.GetRecipeSchematic, ids[k], false)))
        end
      end
    end
  end
  add("Alte Funktionen: GetNumTradeSkills=" .. tostring(rawget(G, "GetNumTradeSkills") ~= nil) .. " GetTradeSkillLine=" .. tostring(rawget(G, "GetTradeSkillLine") ~= nil)
      .. " GetNumCrafts=" .. tostring(rawget(G, "GetNumCrafts") ~= nil))
  local n = G.GetNumTradeSkills and G.GetNumTradeSkills() or 0
  add("Shim: GetNumTradeSkills() = " .. tostring(n) .. ", Beruf = " .. dump({ G.GetTradeSkillLine and G.GetTradeSkillLine() }))
  for k = 1, math.min(n, 3) do
    local name = G.GetTradeSkillInfo(k)
    local reg = {}
    local nr = G.GetTradeSkillNumReagents(k) or 0
    for j = 1, nr do
      local rn, _, rc = G.GetTradeSkillReagentInfo(k, j)
      table.insert(reg, tostring(rc) .. "x " .. tostring(rn))
    end
    add("  " .. k .. ": " .. tostring(name) .. " | Link " .. tostring(G.GetTradeSkillItemLink(k)) .. " | " .. table.concat(reg, ", "))
  end
  add("")
  add("-- Fertigkeiten --")
  add("GetProfessions: " .. tostring(G.GetProfessions ~= nil) .. ", GetProfessionInfo: " .. tostring(G.GetProfessionInfo ~= nil) .. ", C_SkillInfo: " .. tostring(G.C_SkillInfo ~= nil))
  if G.C_SkillInfo then
    local names = {}
    for k, v in pairs(G.C_SkillInfo) do if type(v) == "function" then table.insert(names, k) end end
    table.sort(names)
    add("C_SkillInfo: " .. table.concat(names, ", "))
  end
  local p = professions()
  for i = 1, table.getn(p) do add("  " .. p[i].name .. " " .. p[i].rank .. "/" .. p[i].max) end
  add("")
  add("-- Sonstiges --")
  add("UIDropDownMenu_SetText: " .. tostring(G.UIDropDownMenu_SetText ~= nil) .. ", ToggleDropDownMenu: " .. tostring(G.ToggleDropDownMenu ~= nil))
  add("ChatFrameUtil.OpenChat: " .. tostring(G.ChatFrameUtil and G.ChatFrameUtil.OpenChat ~= nil) .. ", ChatFrame_OpenChat: " .. tostring(G.ChatFrame_OpenChat ~= nil))
  add("Gildenliste (1): " .. dump({ G.BBGuildRosterInfo and G.BBGuildRosterInfo(1) }))
  local sk = {}
  if G.BananaForever and G.BananaForever.skipped then for k in pairs(G.BananaForever.skipped) do table.insert(sk, k) end end
  table.sort(sk)
  add("Uebersprungene Ereignisse: " .. table.concat(sk, ", "))
  return table.concat(L, "\n")
end

G.SLASH_BCFE1 = "/bcfe"
G.SlashCmdList["BCFE"] = function(msg)
  local ok, text = pcall(report)
  showText(ok and text or ("Fehler in der Diagnose: " .. tostring(text)))
end
