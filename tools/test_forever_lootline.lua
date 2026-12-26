-- Lauftest der Forever-Fassung von BananaLootline mit einem Stub des Forever-Clients.
--   cd BananaLootline && lua5.1 ../tools/test_forever_lootline.lua
-- Nachgebildet: Lua 5.1, Handler bekommen (self, event, ...), es gibt kein this/arg1, string.gfind wirft einen Fehler,
-- SetBackdrop nur mit BackdropTemplate, SetTexture(r,g,b) wirft, GetInventorySlotInfo("RangedSlot") wirft,
-- GetItemInfo nur unter C_Item (mit Gegenstandsstufe an 4. Stelle), keine Talent-/Ruf-Funktionen alter Art,
-- Dropdown-Eintraege werden mit func(button) aufgerufen. Blizzard-Funktionen von GameTooltip duerfen nicht ersetzt werden.
local ok = true
local function check(c, msg) if not c then ok = false; print("FEHLER: " .. msg) end end

string.gfind = function() error("string.gfind is renamed to string.gmatch") end
date = os.date
time = os.time
local now = 1000
GetTime = function() return now end

-- ---------------------------------------------------------------- Frames
local NUM = { GetWidth = 200, GetHeight = 200, GetLeft = 100, GetRight = 300, GetTop = 500, GetBottom = 300,
  GetEffectiveScale = 1, GetScale = 1, GetFrameLevel = 1, GetNumber = 0, GetStringWidth = 50, GetStringHeight = 12,
  GetVerticalScroll = 0, GetVerticalScrollRange = 0, NumLines = 0 }
local frames = {}
local function newObj(kind, name, tpl)
  local o = { kind = kind, name = name, shown = true, scripts = {}, text = nil, events = {}, value = 0 }
  local M = {}
  M.SetScript = function(self, n, f) self.scripts[n] = f end
  M.GetScript = function(self, n) return self.scripts[n] end
  M.HookScript = function(self, n, f)
    local old = self.scripts[n]
    self.scripts[n] = function(a, b, c, d) if old then old(a, b, c, d) end f(a, b, c, d) end
  end
  M.RegisterEvent = function(self, ev)
    if ev == "CHARACTER_POINTS_CHANGED" then error("Attempt to register unknown event") end
    self.events[ev] = true
  end
  M.UnregisterEvent = function(self, ev) self.events[ev] = nil end
  M.Show = function(self) self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end
  M.Hide = function(self) self.shown = false end
  M.IsShown = function(self) return self.shown end
  M.IsVisible = function(self) return self.shown end
  M.SetText = function(self, t) self.text = t end
  M.GetText = function(self) return self.text end
  M.GetName = function(self) return self.name end
  M.GetCenter = function() return 100, 100 end
  M.GetMinMaxValues = function(self) return self.min or 0, self.max or 0 end
  M.SetMinMaxValues = function(self, a, b) self.min, self.max = a, b end
  M.SetValue = function(self, v) self.value = v if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
  M.GetValue = function(self) return self.value end
  M.CreateTexture = function(self, n, layer)
    if layer and not ({ BACKGROUND = 1, BORDER = 1, ARTWORK = 1, OVERLAY = 1, HIGHLIGHT = 1 })[layer] then error("bad layer " .. tostring(layer)) end
    local t = newObj("Texture")
    t.SetTexture = function(self, a, b, c) if type(a) == "number" and type(b) == "number" then error("SetTexture with color") end end
    t.SetColorTexture = function() end
    return t
  end
  M.CreateFontString = function(self, n, layer)
    if layer and not ({ BACKGROUND = 1, BORDER = 1, ARTWORK = 1, OVERLAY = 1, HIGHLIGHT = 1 })[layer] then error("bad layer " .. tostring(layer)) end
    return newObj("FontString", n)
  end
  if tpl and string.find(tpl, "BackdropTemplate", 1, true) then
    M.SetBackdrop = function() end
    M.SetBackdropColor = function() end
    M.SetBackdropBorderColor = function() end
  end
  setmetatable(o, { __index = function(t, k)
    if M[k] then return M[k] end
    if NUM[k] then return function() return NUM[k] end end
    if k == "SetBackdrop" or k == "SetBackdropColor" or k == "SetBackdropBorderColor" then return nil end
    if type(k) == "string" and string.find(k, "^%u") then return function() end end
    return nil
  end })
  return o
end

local tipLines = {}
function CreateFrame(kind, name, parent, tpl)
  local f = newObj(kind, name, tpl)
  f.parent = parent
  f.GetParent = function(self) return self.parent end
  if name then _G[name] = f end
  if kind == "GameTooltip" and name then
    f.NumLines = function() return table.getn(tipLines) end
    f.SetHyperlink = function(self, link)
      for i = 1, 30 do _G[name .. "TextLeft" .. i] = nil end
      for i = 1, table.getn(tipLines) do
        local fs = newObj("FontString") fs.text = tipLines[i] _G[name .. "TextLeft" .. i] = fs
        _G[name .. "TextRight" .. i] = newObj("FontString")
      end
    end
    f.SetInventoryItem = f.SetHyperlink
  end
  if tpl and string.find(tpl, "UIDropDownMenuTemplate", 1, true) and name then
    _G[name .. "Button"] = newObj("Button") _G[name .. "Text"] = newObj("FontString")
  end
  if tpl and string.find(tpl, "UIPanelScrollFrameTemplate", 1, true) and name then _G[name .. "ScrollBar"] = newObj("Slider") end
  table.insert(frames, f)
  return f
end

UIParent = newObj("Frame", "UIParent")
WorldFrame = newObj("Frame", "WorldFrame")
Minimap = newObj("Frame", "Minimap")
DEFAULT_CHAT_FRAME = { AddMessage = function(self, m) end }
ChatFontNormal = {}
UISpecialFrames = {}
SlashCmdList = {}
local errh
seterrorhandler = function(f) errh = f end
geterrorhandler = function() return errh end
issecretvalue = function() return false end

-- GameTooltip: Methoden duerfen nur per hooksecurefunc ergaenzt, nicht ersetzt werden
local tipRaw = newObj("GameTooltip", "GameTooltip")
local tipOrig = {}
for _, n in ipairs({ "SetHyperlink", "SetBagItem", "SetInventoryItem", "SetLootItem", "Hide", "AddLine", "AddDoubleLine", "SetOwner", "Show", "SetText" }) do
  tipOrig[n] = function() end
end
local tipCurrent
tipOrig.SetHyperlink = function(self, l) tipCurrent = l end
tipOrig.SetBagItem = function(self) tipCurrent = "|cff1eff00|Hitem:10019::::::::40:::::::|h[Dreamweave Gloves]|h|r" end
local replaced = {}
local hooks = {}
GameTooltip = setmetatable({}, {
  __index = function(t, k)
    if k == "GetItem" then return function() return "Dreamweave Gloves", tipCurrent end end
    if tipOrig[k] then
      return function(self, a, b, c)
        local r = tipOrig[k](self, a, b, c)
        for _, h in ipairs(hooks[k] or {}) do h(self, a, b, c) end
        return r
      end
    end
    return tipRaw[k]
  end,
  __newindex = function(t, k, v) replaced[k] = true rawset(t, k, v) end,
})
function hooksecurefunc(tbl, name, fn)
  if tbl == GameTooltip then hooks[name] = hooks[name] or {} table.insert(hooks[name], fn) return end
  local old = tbl[name]
  rawset(tbl, name, function(a, b, c, d) local r = old(a, b, c, d) fn(a, b, c, d) return r end)
end

-- ---------------------------------------------------------------- Dropdown (neues Aufrufschema)
local ddItems = {}
function UIDropDownMenu_AddButton(info) table.insert(ddItems, info) end
function ToggleDropDownMenu(level, value, dd)
  ddItems = {}
  dd.initialize(dd, level)
end
function CloseDropDownMenus() end

-- ---------------------------------------------------------------- Spiel-API (Forever)
C_ChatInfo = { RegisterAddonMessagePrefix = function() end, SendAddonMessage = function() end,
  IsAddonMessagePrefixRegistered = function() return true end }
C_AddOns = {
  GetAddOnMetadata = function(a, f) if f == "Version" then return "0.24.6" end end,
  IsAddOnLoaded = function() return false end,
  GetNumAddOns = function() return 1 end,
  GetAddOnInfo = function(i) return "BananaLootline", "BananaLootline", "", true, nil end,
  GetAddOnEnableState = function() return 2 end,
}
C_Container = { GetContainerNumSlots = function() return 16 end, GetContainerItemLink = function() return nil end,
  GetContainerItemInfo = function() return nil end }
C_Bank = {}
C_Item = {
  GetItemInfo = function(a)
    local id = tonumber(a) or tonumber(string.match(tostring(a), "item:(%d+)"))
    if id == 10019 then
      return "Dreamweave Gloves", "|cff1eff00|Hitem:10019::::::::40:::::::|h[Dreamweave Gloves]|h|r", 2, 40, 35, "Armor", "Cloth", 1, "INVTYPE_HAND", 132939
    end
    return nil
  end,
  GetItemCount = function() return 0 end,
}
C_Reputation = { GetNumFactions = function() return 1 end,
  GetFactionDataByIndex = function(i) return { name = "Stormwind", reaction = 6, isHeader = false } end }
GetBuildInfo = function() return "2026.12.19", "16001", "Dec 19 2026", 16001 end
GetLocale = function() return "enUS" end
UnitName = function() return "Testhunt" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 40 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitFactionGroup = function() return "Alliance" end
UnitAffectingCombat = function() return false end
GetRealZoneText = function() return "Ironforge" end
GetCursorPosition = function() return 0, 0 end
UnitStat = function(u, i) return 50, 55, 5, 0 end
UnitArmor = function() return 900, 950, 950, 50, 0 end
UnitAttackBothHands = function() return 200, 0 end
UnitDamage = function() return 40, 60 end
UnitAttackSpeed = function() return 2.0 end
UnitAttackPower = function() return 300, 20, 0 end
UnitRangedAttack = function() return 200, 0 end
UnitRangedAttackPower = function() return 320, 20, 0 end
UnitRangedDamage = function() return 3.0, 50, 70 end
UnitDefense = function() return 200, 0 end
UnitHealthMax = function() return 2000 end
UnitManaMax = function() return 1500 end
UnitExists = function() return true end
GetCritChance = function() return 5 end
GetRangedCritChance = function() return 6 end
GetSpellCritChance = function() return 2 end
GetDodgeChance = function() return 4 end
GetParryChance = function() return 0 end
GetBlockChance = function() return 0 end
GetSpellBonusDamage = function() return 0 end
GetSpellBonusHealing = function() return 0 end
GetZoneText = GetRealZoneText
GetCVar = function() return "0" end
local SLOTS = { HeadSlot = 1, NeckSlot = 2, ShoulderSlot = 3, ShirtSlot = 4, ChestSlot = 5, WaistSlot = 6, LegsSlot = 7, FeetSlot = 8,
  WristSlot = 9, HandsSlot = 10, Finger0Slot = 11, Finger1Slot = 12, Trinket0Slot = 13, Trinket1Slot = 14, BackSlot = 15,
  MainHandSlot = 16, SecondaryHandSlot = 17, TabardSlot = 19 }
GetInventorySlotInfo = function(n)
  if not SLOTS[n] then error("Invalid inventory slot in GetInventorySlotInfo") end
  return SLOTS[n], "tex"
end
GetInventoryItemLink = function(u, id)
  if id == 10 then return "|cff1eff00|Hitem:10019::::::::40:::::::|h[Dreamweave Gloves]|h|r" end
end
GetInventoryItemTexture = function() return nil end
tipLines = { "Dreamweave Gloves", "Binds when equipped", "Hands", "Cloth", "45 Armor", "+5 Agility", "+8 Stamina", "Requires Level 35" }

-- ---------------------------------------------------------------- Laden in .toc-Reihenfolge
local toc = io.open("BananaLootline_Mainline.toc"):read("*a")
check(string.find(toc, "## Interface: 16001", 1, true) ~= nil, "Interface 16001")
local files = {}
for line in string.gmatch(toc, "[^\r\n]+") do
  if not string.find(line, "^#") and string.find(line, "%S") then table.insert(files, (string.gsub(line, "\\", "/"))) end
end
check(files[1] == "Compat_Forever.lua" and files[2] == "Lootline_Forever.lua", "Compat zuerst")
local function run(fn, ...)
  local res = { pcall(fn, ...) }
  if not res[1] then check(false, "Lua-Fehler: " .. tostring(res[2])) end
  return res[1]
end
for _, f in ipairs(files) do
  local chunk, err = loadfile(f)
  check(chunk ~= nil, "laden " .. f .. ": " .. tostring(err))
  if chunk then run(chunk) end
end
check(BB_FOREVER == true, "Compat aktiv")
check(BananaLootline ~= nil and BananaLootline.UI ~= nil, "Lootline geladen")
local BLL = BananaLootline

-- keine Blizzard-Funktion von GameTooltip ersetzt
for k in pairs(replaced) do check(false, "GameTooltip." .. k .. " ersetzt (Taint)") end
check(hooks.SetHyperlink and hooks.SetBagItem, "Tooltip per hooksecurefunc")

-- Ereignisse wie im Forever-Client: (self, event, ...) und kein this/arg1
local function fire(ev, a1, a2)
  for _, f in ipairs(frames) do
    if f.events[ev] and f.scripts.OnEvent then run(f.scripts.OnEvent, f, ev, a1, a2) end
  end
end
local function update(sec)
  for _ = 1, sec * 10 do
    now = now + 0.1
    for _, f in ipairs(frames) do if f.scripts.OnUpdate then run(f.scripts.OnUpdate, f, 0.1) end end
  end
end
fire("ADDON_LOADED", "BananaLootline")
fire("VARIABLES_LOADED")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
check(this == nil and arg1 == nil, "this/arg1 nach dem Handler zurueckgesetzt")
check(BLL.initialized, "initialisiert")
update(15)
check(BLL.Gear.equipped.HandsSlot ~= nil, "Handschuhe erkannt")
local st = BLL.Gear.equipped.HandsSlot and BLL.Gear.equipped.HandsSlot.stats or {}
check(st.AGI == 5 and st.STA == 8, "Werte aus dem Tooltip: AGI " .. tostring(st.AGI) .. " STA " .. tostring(st.STA))
check(BLLSlotInfo("RangedSlot") == 18, "RangedSlot feste Nummer")
check(BLLGetFactionInfo(1) == "Stormwind", "Ruf ueber C_Reputation")

-- Fenster oeffnen, Befehle
run(SlashCmdList["BANANALOOTLINE"] or SlashCmdList["BLL"] or function() check(false, "kein /bll") end, "")
run(SlashCmdList["BANANALOOTLINE"] or SlashCmdList["BLL"], "selftest")
run(SlashCmdList["BLLFE"], "")
check(BananaLootlineForeverEdit and BananaLootlineForeverEdit.text and string.find(BananaLootlineForeverEdit.text, "Forever%-Diagnose") ~= nil, "/bllfe Bericht")

-- Suche bis zum Ende
local C = BLL.Candidates
run(C.Run, C)
local n = 0
while C.state ~= "ready" and C.state ~= "failed" and n < 200000 do run(C.Tick, C, 1) n = n + 1 end
check(C.state == "ready", "Suche fertig: " .. tostring(C.state) .. (C.lastError and (" " .. tostring(C.lastError.msg)) or ""))

-- Dropdowns: Eintrag anklicken wie im neuen Client (func(button))
for _, dn in ipairs({ "BananaLootlineSpecDD", "BananaLootlineSourceDD", "BananaLootlineWeightsDD" }) do
  local dd = _G[dn]
  check(dd ~= nil, dn .. " vorhanden")
  if dd then
    ToggleDropDownMenu(1, nil, dd)
    local clicked = 0
    for _, info in ipairs(ddItems) do
      if info.func and info.value ~= nil then
        run(info.func, { value = info.value }, nil, nil, true)
        clicked = clicked + 1
        break
      end
    end
    check(clicked > 0, dn .. " Eintrag geklickt")
  end
end

-- Statgewichte: Hoch/Runter-Pfeile wie im Forever-Client (OnClick(self, button), kein this)
local X = BLL.WeightsUI
if not (X.panel and X.panel:IsShown()) then run(X.Toggle, X) end
local row
for _, r in ipairs(X.panel and X.panel.rows or {}) do if r.edit.stat and r.shown then row = r break end end
check(row ~= nil, "Gewichtszeile sichtbar")
if row then
  local before = X.work[row.edit.stat] or 0
  run(row.up.scripts.OnClick, row.up, "LeftButton")
  check(math.abs((X.work[row.edit.stat] or 0) - before - X:StepFor(row.edit.stat)) < 0.0001, "Pfeil hoch aendert den Wert")
  run(row.down.scripts.OnClick, row.down, "LeftButton")
  check(math.abs((X.work[row.edit.stat] or 0) - before) < 0.0001, "Pfeil runter zurueck")
  check(table.getn(X.panel.rows) * 18 + 96 + 84 <= X.panel:GetHeight() + 0.01 or X.rowCount == 8, "Zeilen passen ins Fenster")
end

-- Tooltip-Hook (mitlesen) laeuft ohne Fehler
BananaLootlineDB.tooltipSources = true
run(function() GameTooltip:SetBagItem(0, 1) end)
update(1)

-- string.gfind darf im Lootline-Code nicht mehr vorkommen
for _, f in ipairs(files) do
  if not string.find(f, "^Data/") and f ~= "Compat_Forever.lua" then
    local src = io.open(f):read("*a")
    check(not string.find(src, "string%.gfind%("), f .. " nutzt noch string.gfind")
    local code = string.gsub(src, "%-%-[^\n]*", "")
    check(not string.find(code, "[^%w_B]CreateFrame%("), f .. " nutzt noch CreateFrame")
  end
end

print(ok and "ALLE TESTS OK" or "TESTS FEHLGESCHLAGEN")
