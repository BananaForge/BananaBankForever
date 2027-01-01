-- Forever-Stub (Lua 5.1): moderne API, KEIN this/arg1, string.gfind wirft, SetBackdrop nur mit BackdropTemplate
local G = _G
G.string.gfind = function() error("string.gfind was renamed to string.gmatch") end
G.math.mod = nil
G.table.getn = nil          -- Forever hat getn nicht mehr (Compat legt es an)
_T = 1000
function G.GetTime() return _T end
function G.GetLocale() return "deDE" end
function G.IsShiftKeyDown() return false end
function G.IsControlKeyDown() return false end
function G.IsAltKeyDown() return false end
function G.issecretvalue() return false end
function G.hooksecurefunc(a, b, c)
  if type(a) == "table" then local o = a[b] a[b] = function(...) local r = o(...) c(...) return r end
  else local o = G[a] G[a] = function(...) local r = o(...) b(...) return r end end
end
local errh = function(m) ERRORS[#ERRORS + 1] = tostring(m) end
ERRORS = {}
function G.seterrorhandler(f) errh = f end
function G.geterrorhandler() return errh end
G.SlashCmdList = {}
G.UIParent = nil
G.CHAT = {}
G.DEFAULT_CHAT_FRAME = { AddMessage = function(self, m) CHAT[#CHAT + 1] = m end }
G.ChatFontNormal = {}
G.ChatFrame1EditBox = nil
G.SOUNDKIT = { RAID_WARNING = 8959, IG_MAINMENU_OPTION_CHECKBOX_ON = 856, UI_LEVELUP = 888, AUCTION_WINDOW_OPEN = 5274 }
SOUNDS = {}
function G.PlaySound(id) assert(type(id) == "number", "PlaySound braucht eine Zahl: " .. tostring(id)) SOUNDS[#SOUNDS + 1] = id end
function G.PlaySoundFile() end

-- Gruppe
GROUP = { raid = false, n = 1, leader = true }
local NAMES = { "Lumi", "Bob-Neptulon", "Carla", "Dagmar", "Egon", "Fritz" }
function G.IsInRaid() return GROUP.raid end
function G.IsInGroup() return GROUP.n > 1 end
function G.GetNumGroupMembers() return GROUP.n end
function G.GetNumSubgroupMembers() return GROUP.raid and 0 or math.max(0, GROUP.n - 1) end
function G.UnitIsGroupLeader(u) return u == "player" and GROUP.leader end
function G.UnitIsUnit(a, b) if a == b then return true end local i = tonumber(string.match(a, "raid(%d+)")) return i == 1 and b == "player" end
function G.GetRaidRosterInfo(i) local n = NAMES[i] if not n then return nil end return n, (i == 1 and 2 or 0), 1, 60, "Hunter", "HUNTER", "Zone", true, false, "NONE", false end
function G.UnitName(u)
  if u == "player" then return "Lumi" end
  local i = tonumber(string.match(u or "", "raid(%d+)")) or (tonumber(string.match(u or "", "party(%d+)")) and tonumber(string.match(u, "party(%d+)")) + 1)
  local n = i and NAMES[i]
  if n then return (string.gsub(n, "%-.*$", "")) end
end
function G.UnitClass() return "Jaeger", "HUNTER" end
function G.UnitIsDead() return false end
function G.UnitInRaid() return nil end
function G.GetRealZoneText() return "Molten Core" end
function G.GetZoneText() return "Molten Core" end
function G.IsInInstance() return true, "raid" end
function G.GetGuildInfo() return "Bananen" end
function G.GetRealmName() return "Realm" end
function G.GetNumAddOns() return 0 end

-- Beute (Forever-Art: Zahl-Methode ohne IDs, Slot-Reihenfolge icon,name,qty,currency,quality)
LOOT = { items = {}, method = 2 }
C_PartyInfo = { GetLootMethod = function() return LOOT.method end, SetLootMethod = function(n, who) LOOT.set = { n, who } end }
function G.GetNumLootItems() return table.getn and #LOOT.items or #LOOT.items end
function G.GetLootSlotLink(i) return LOOT.items[i] and LOOT.items[i].link end
function G.GetLootSlotInfo(i) local it = LOOT.items[i] if not it then return end return "Interface\\Icons\\X", it.name, 1, nil, it.q or 4, false, false end
function G.GetMasterLootCandidate(slot, i) local n = NAMES[i] return n end
function G.GiveMasterLoot(slot, idx) LOOT.given = { slot, idx } end
LootFrame = nil

-- Chat / Addon-Nachrichten
SENTCHAT, SENTADDON, PREFIXES = {}, {}, {}
C_ChatInfo = {
  RegisterAddonMessagePrefix = function(p) PREFIXES[p] = true return true end,
  IsAddonMessagePrefixRegistered = function(p) return PREFIXES[p] end,
  SendAddonMessage = function(p, m, ch, t) assert(PREFIXES[p], "Prefix nicht registriert: " .. tostring(p)) assert(string.len(m) <= 255, "zu lang") SENTADDON[#SENTADDON + 1] = { p, m, ch, t } return 0 end,
  SendChatMessage = function(m, t, l, target) SENTCHAT[#SENTCHAT + 1] = { m, t, target } end,
}
SendChatMessage = nil  -- im Stub nur ueber C_ChatInfo

-- Taschen/Items (Compat legt die alten Namen an)
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemLink = function() end, GetContainerItemInfo = function() end,
  PickupContainerItem = function() end, SplitContainerItem = function() end, UseContainerItem = function() end, GetBagName = function() end, ContainerIDToInventoryID = function() end }
C_Item = { GetItemInfo = function(id)
  local n = type(id) == "number" and id or tonumber(string.match(tostring(id), "item:(%d+)"))
  if not n then return nil end
  return "Item" .. n, "|cff9d9d9d|Hitem:" .. n .. ":0:0:0:0:0:0:0|h[Item" .. n .. "]|h|r", 4, 60, 55, "Armor", "Cloth", 1, "INVTYPE_HEAD", 133000 end,
  GetItemCount = function() return 0 end, GetItemNameByID = function(n) return "Item" .. n end }
C_Bank = {}
C_GuildInfo = {}
C_AddOns = { GetAddOnMetadata = function() return "x" end, IsAddOnLoaded = function() return false end }
C_Timer = { After = function(s, f) TIMERS = TIMERS or {} table.insert(TIMERS, { s, f }) end }
function G.GetAddOnMetadata() return "3.76" end
function G.debugstack() return "Interface/AddOns/BananaLootRaider/BananaLootRaider.lua:1:" end
function G.GetCursorInfo() end
function G.GetCursorPosition() return 100, 100 end
function G.GetScreenWidth() return 1920 end
function G.GetScreenHeight() return 1080 end
function G.GetCVar() return "1" end
function G.IsAddOnLoaded() return false end
function G.GetTradePlayerItemLink() end
function G.GetTradeTargetItemLink() end
function G.GetTradePlayerItemInfo() end
function G.GetTradeTargetItemInfo() end
function G.GetPlayerTradeMoney() return 0 end
function G.GetTargetTradeMoney() return 0 end
function G.GetInventoryItemLink() end
function G.GetCoinText() return "" end
function G.GetNumSkillLines() return 0 end
function G.UnitExists() return false end
function G.UnitIsPlayer() return false end
function G.GetNumTalentTabs() return 0 end
function G.InCombatLockdown() return false end
function G.RequestTimePlayed() end
function G.GetGameTime() return 12, 0 end
function G.GetSpellInfo() end
function G.GetItemQualityColor() return 1, 1, 1, "|cffffffff" end
function G.GetItemIcon() return "Interface\\Icons\\X" end
function G.strsplit(d, s) local r = {} for p in string.gmatch(s .. d, "(.-)" .. d) do r[#r + 1] = p end return unpack(r) end
G.RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
G.ITEM_QUALITY_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, hex = "|cffffffff" } end })
G.CHAT_FRAMES = {} TICKF = {}
G.UISpecialFrames = {}
G.UIDROPDOWNMENU_MENU_LEVEL = 1
G.TIME = 1800000000
local realtime = os.time
G.date = os.date
G.time = function(t) if t then return realtime(t) end return TIME end

-- Frames
local KNOWN_EVENTS = { ADDON_LOADED = 1, PLAYER_LOGIN = 1, PLAYER_ENTERING_WORLD = 1, CHAT_MSG_ADDON = 1, CHAT_MSG_WHISPER = 1, CHAT_MSG_SYSTEM = 1,
  CHAT_MSG_PARTY = 1, CHAT_MSG_RAID = 1, CHAT_MSG_RAID_LEADER = 1, CHAT_MSG_RAID_WARNING = 1, CHAT_MSG_COMBAT_HOSTILE_DEATH = 1,
  LOOT_OPENED = 1, LOOT_CLOSED = 1, PLAYER_TARGET_CHANGED = 1, TRADE_ACCEPT_UPDATE = 1, PLAYER_REGEN_DISABLED = 1, ZONE_CHANGED_NEW_AREA = 1,
  PARTY_LOOT_METHOD_CHANGED = 1, GROUP_ROSTER_UPDATE = 1, CHAT_MSG_CHANNEL = 1, UI_INFO_MESSAGE = 1, UI_ERROR_MESSAGE = 1, MAIL_SHOW = 1, MAIL_CLOSED = 1, TRADE_SHOW = 1, TRADE_CLOSED = 1 }
-- nicht vorhanden in Forever: RAID_ROSTER_UPDATE, PARTY_MEMBERS_CHANGED
local NUM = { GetWidth = 100, GetHeight = 20, GetStringWidth = 50, GetStringHeight = 12, GetLeft = 10, GetRight = 110, GetTop = 100, GetBottom = 80,
  GetScale = 1, GetEffectiveScale = 1, GetValue = 0, GetVerticalScroll = 0, GetVerticalScrollRange = 0, GetNumLines = 0, GetID = 0, GetAlpha = 1,
  GetFrameLevel = 1, GetNumPoints = 0, GetMaxLetters = 0, GetNumber = 0, GetMinMaxValues = 0, GetCursorPosition = 0, GetTextWidth = 50 }
FRAMES = {}
local function newObj(ftype, name, parent, tpl)
  local o = { __type = ftype, __name = name, __parent = parent, __tpl = tpl or "", __scripts = {}, __events = {}, __shown = true, __text = "" }
  setmetatable(o, { __index = function(t, k)
    if type(k) ~= "string" then return nil end
    if k == "SetScript" then return function(self, n, f) self.__scripts[n] = f end end
    if k == "GetScript" then return function(self, n) return self.__scripts[n] end end
    if k == "HookScript" then return function(self, n, f) local old = self.__scripts[n] self.__scripts[n] = function(...) if old then old(...) end f(...) end end end
    if k == "RegisterEvent" then return function(self, ev) if not KNOWN_EVENTS[ev] then error("Unknown event: " .. tostring(ev)) end self.__events[ev] = true end end
    if k == "UnregisterEvent" then return function(self, ev) self.__events[ev] = nil end end
    if k == "RegisterAllEvents" then return function() end end
    if k == "Show" then return function(self) self.__shown = true end end
    if k == "Hide" then return function(self) self.__shown = false end end
    if k == "IsShown" or k == "IsVisible" then return function(self) return self.__shown end end
    if k == "SetText" then return function(self, v) self.__text = v end end
    if k == "GetText" then return function(self) return self.__text end end
    if k == "SetChecked" then return function(self, v) self.__chk = v end end
    if k == "GetChecked" then return function(self) return self.__chk end end
    if k == "GetParent" then return function(self) return self.__parent end end
    if k == "GetName" then return function(self) return self.__name end end
    if k == "SetBackdrop" or k == "SetBackdropColor" or k == "SetBackdropBorderColor" then
      if not string.find(t.__tpl, "BackdropTemplate", 1, true) and t.__type ~= "GameTooltip" then return nil end
      return function(self) end
    end
    if k == "CreateTexture" or k == "CreateFontString" then return function(self, n, layer) 
      if layer and not ({ BACKGROUND = 1, BORDER = 1, ARTWORK = 1, OVERLAY = 1, HIGHLIGHT = 1 })[layer] then error("bad layer " .. tostring(layer)) end
      return newObj(k == "CreateTexture" and "Texture" or "FontString", n, self) end end
    if k == "GetFontString" or k == "GetThumbTexture" or k == "GetNormalTexture" or k == "GetHighlightTexture" or k == "GetScrollChild" then return function(self) return newObj("sub", nil, self) end end
    if k == "SetTexture" then return function(self, a, b, c) if type(a) == "number" and type(b) == "number" and type(c) == "number" then error("SetTexture(r,g,b) gibt es nicht mehr") end end end
    if k == "SetGradientAlpha" then return nil end
    if k == "SetFont" or k == "SetFontObject" then return function() end end
    if NUM[k] then local v = NUM[k] return function() return v end end
    if string.find(k, "^%u") then return function(self) return self end end
    return nil
  end })
  return o
end
UIParent = newObj("Frame", "UIParent", nil, "")
Minimap = newObj("Frame", "Minimap")
GameTooltip = newObj("GameTooltip", "GameTooltip")
WorldFrame = newObj("Frame", "WorldFrame")
function G.CreateFrame(ftype, name, parent, tpl)
  local o = newObj(ftype, name, parent, tpl)
  TICKF[#TICKF+1]=o
  if name then
    _G[name] = o FRAMES[name] = o
    if tpl and (string.find(tpl, "CheckButton") or string.find(tpl, "UIPanelButton")) then _G[name .. "Text"] = newObj("FontString", name .. "Text", o) end
    if tpl and string.find(tpl, "UIPanelScrollFrameTemplate") then _G[name .. "ScrollBar"] = newObj("Slider", name .. "ScrollBar", o) end
  end
  return o
end
function G.fire(frame, ev, a1, a2, a3, a4, a5)
  assert(frame.__events[ev], "Frame nicht fuer " .. ev .. " registriert")
  local h = frame.__scripts.OnEvent
  assert(h, "kein OnEvent")
  h(frame, ev, a1, a2, a3, a4, a5)
end
-- Gesamtliste aller Frames mit Registrierung fuer ein Ereignis
function G.fireAll(ev, a1, a2, a3, a4, a5)
  local n = 0
  for name, f in pairs(FRAMES) do
    if f.__events[ev] and f.__scripts.OnEvent then f.__scripts.OnEvent(f, ev, a1, a2, a3, a4, a5) n = n + 1 end
  end
  return n
end
function G.tick(sec)
  _T = _T + sec
  for name, f in pairs(FRAMES) do
    local h = f.__scripts.OnUpdate
    if h and f.__shown then h(f, sec) end
  end
end
function G.GetChannelName(i) if i == 1 then return 4, "World" end return 0, nil end
KNOWN_EVENTS_EXTRA = true
