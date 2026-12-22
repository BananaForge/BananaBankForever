-- BananaBank: Kompatibilitaetsschicht fuer den OctoWoW-Forever-Client (Lua 5.1, moderne API)
-- Wird als ERSTE Datei geladen. Im 1.12er Client macht sie nichts.
-- Prinzip: der 1.12-Code bleibt, fehlende Alt-Funktionen werden nachgebildet. Blizzard-Funktionen,
-- die es noch gibt (CreateFrame, getglobal, PlaySound, GetInboxItem), werden NICHT ueberschrieben
-- (das wuerde Blizzards eigenen Code "tainten"); stattdessen nutzt der BananaBank-Code die
-- Namen BBCreateFrame, BBGetGlobal, BBPlaySound, BBGetInboxItem, die hier (bzw. im 1.12er Client
-- als einfache Durchreicher) definiert sind.
-- Neue Datei fuer Forever -> in der .toc ganz oben eintragen.

local G = _G or getfenv(0)

-- im 1.12er Client (kein C_ChatInfo): nur die Durchreicher anlegen und fertig
if not G.C_ChatInfo then
  G.BBCreateFrame = G.CreateFrame
  G.BBGetGlobal = G.getglobal
  G.BBPlaySound = G.PlaySound
  G.BBGetInboxItem = G.GetInboxItem
  G.BBgfind = string.gfind
  G.BBFauxScroll = function(h, fn) return G.FauxScrollFrame_OnVerticalScroll(h, fn) end
  return
end

BananaForever = { version = "0.1.2", errors = {}, skipped = {}, log = {} }
local FE = BananaForever
G.BB_FOREVER = true

local function flog(s)
  local n = table.getn(FE.log) + 1
  FE.log[n] = (date and date("%H:%M:%S") or "") .. " " .. s
  if n > 200 then table.remove(FE.log, 1) end
end

-- ---------------------------------------------------------------- Lua 5.0 -> 5.1
-- WICHTIG: nur schreiben, wenn der Name fehlt. Jede Zuweisung an ein vorhandenes Global (tinsert, format, floor ...)
-- oder an table/string/math wuerde es als "von BananaBank" markieren und Blizzards eigenen Code tainten.
local function setIfNil(name, v) if rawget(G, name) == nil then G[name] = v end end
if not table.getn then table.getn = function(t) local n = 0 while t[n + 1] ~= nil do n = n + 1 end return n end end
if not math.mod then math.mod = math.fmod end
-- string.gfind ist im Forever-Client eine Fehler-Attrappe ("renamed to string.gmatch"): eigener Name
G.BBgfind = string.gmatch
setIfNil("getn", table.getn)
setIfNil("tinsert", table.insert)
setIfNil("tremove", table.remove)
setIfNil("mod", function(a, b) return a - math.floor(a / b) * b end)
setIfNil("strlen", string.len)
setIfNil("strsub", string.sub)
setIfNil("strfind", string.find)
setIfNil("strlower", string.lower)
setIfNil("strupper", string.upper)
setIfNil("gsub", string.gsub)
setIfNil("format", string.format)
setIfNil("floor", math.floor)
setIfNil("getglobal", function(n) return G[n] end)
setIfNil("setglobal", function(n, v) G[n] = v end)

local function shim(name, fn)
  if rawget(G, name) == nil then G[name] = fn end
end

-- ---------------------------------------------------------------- Handler: this / event / arg1..arg9
local saveThis, saveEvent
local function setArgs(self, ev, a1, a2, a3, a4, a5, a6, a7, a8, a9)
  G.this = self
  G.event = ev
  G.arg1, G.arg2, G.arg3, G.arg4, G.arg5, G.arg6, G.arg7, G.arg8, G.arg9 = a1, a2, a3, a4, a5, a6, a7, a8, a9
end

local function wrapHandler(name, fn)
  if type(fn) ~= "function" then return fn end
  if name == "OnEvent" then
    return function(self, ev, a1, a2, a3, a4, a5, a6, a7, a8, a9)
      local ot, oe = G.this, G.event
      local o1, o2, o3, o4 = G.arg1, G.arg2, G.arg3, G.arg4
      setArgs(self, ev, a1, a2, a3, a4, a5, a6, a7, a8, a9)
      fn(self, ev, a1, a2, a3, a4, a5)
      G.this, G.event = ot, oe
      G.arg1, G.arg2, G.arg3, G.arg4 = o1, o2, o3, o4
    end
  elseif name == "OnUpdate" then
    return function(self, elapsed)
      local ot, o1 = G.this, G.arg1
      G.this = self
      G.arg1 = elapsed
      fn(self, elapsed)
      G.this, G.arg1 = ot, o1
    end
  else
    return function(self, a1, a2, a3, a4)
      local ot, o1, o2, o3, o4 = G.this, G.arg1, G.arg2, G.arg3, G.arg4
      G.this = self
      G.arg1, G.arg2, G.arg3, G.arg4 = a1, a2, a3, a4
      local r1, r2 = fn(self, a1, a2, a3, a4)
      G.this, G.arg1, G.arg2, G.arg3, G.arg4 = ot, o1, o2, o3, o4
      return r1, r2
    end
  end
end

-- ---------------------------------------------------------------- Frames
local LAYERS = { BACKGROUND = "BACKGROUND", BORDER = "BORDER", ARTWORK = "ARTWORK", OVERLAY = "OVERLAY", HIGHLIGHT = "HIGHLIGHT" }
local LAYER_MAP = { LOW = "BACKGROUND", MEDIUM = "ARTWORK", HIGH = "OVERLAY", DIALOG = "OVERLAY", TOOLTIP = "OVERLAY" }
local function fixLayer(l)
  if l == nil or LAYERS[l] then return l end
  return LAYER_MAP[l] or "ARTWORK"
end

local function patchTexture(t)
  if type(t) ~= "table" or rawget(t, "__bbpatched") then return t end
  if not pcall(rawset, t, "__bbpatched", true) then return t end
  if t.SetGradient and G.CreateColor then
    rawset(t, "SetGradientAlpha", function(self, orient, r1, g1, b1, a1, r2, g2, b2, a2)
      self:SetGradient(orient, G.CreateColor(r1, g1, b1, a1), G.CreateColor(r2, g2, b2, a2))
    end)
  end
  if t.SetColorTexture and t.SetTexture then
    local oTex = t.SetTexture
    -- 1.12: SetTexture(r, g, b, a) setzt eine Farbe; Forever: SetColorTexture
    rawset(t, "SetTexture", function(self, a, b, c, d)
      if type(a) == "number" and type(b) == "number" and type(c) == "number" then return self:SetColorTexture(a, b, c, d or 1) end
      return oTex(self, a, b, c, d)
    end)
  end
  return t
end

local patch
local function patchFrame(f)
  if type(f) ~= "table" or rawget(f, "__bbpatched") or not f.SetScript then return f end
  if not pcall(rawset, f, "__bbpatched", true) then return f end
  local oSet, oHook, oGet = f.SetScript, f.HookScript, f.GetScript
  local wrapped = {}
  rawset(f, "SetScript", function(self, name, fn)
    local w = wrapHandler(name, fn)
    wrapped[name] = fn and w or nil
    return oSet(self, name, w)
  end)
  if oHook then
    rawset(f, "HookScript", function(self, name, fn) return oHook(self, name, wrapHandler(name, fn)) end)
  end
  if oGet then
    -- die 1.12-Schreibweise frame:GetScript("OnClick")() setzt this auf den Frame
    rawset(f, "GetScript", function(self, name)
      local w = wrapped[name]
      if w then return function(a1, a2, a3, a4) return w(self, a1, a2, a3, a4) end end
      return oGet(self, name)
    end)
  end
  -- unbekannte Ereignisse (im alten Client gueltig) nicht als Fehler werfen
  if f.RegisterEvent then
    local oReg = f.RegisterEvent
    rawset(f, "RegisterEvent", function(self, ev)
      local ok = pcall(oReg, self, ev)
      if not ok then FE.skipped[ev] = true flog("Ereignis nicht vorhanden: " .. tostring(ev)) end
    end)
  end
  if f.CreateTexture then
    local oTex = f.CreateTexture
    rawset(f, "CreateTexture", function(self, name, layer, a, b)
      return patchTexture(oTex(self, name, fixLayer(layer), a, b))
    end)
  end
  if f.CreateFontString then
    local oFs = f.CreateFontString
    rawset(f, "CreateFontString", function(self, name, layer, a)
      return oFs(self, name, fixLayer(layer), a)
    end)
  end
  return f
end
patch = patchFrame

local origCreateFrame = G.CreateFrame
local NOBACKDROP = { GameTooltip = true, Texture = true, FontString = true, Model = true, Cooldown = true }
function G.BBCreateFrame(ftype, name, parent, template, id)
  local tpl = template
  if not NOBACKDROP[ftype or ""] then
    if tpl == nil or tpl == "" then tpl = "BackdropTemplate"
    elseif not string.find(tpl, "BackdropTemplate", 1, true) then tpl = tpl .. ",BackdropTemplate" end
  end
  local ok, f = pcall(origCreateFrame, ftype, name, parent, tpl, id)
  if not ok then
    ok, f = pcall(origCreateFrame, ftype, name, parent, template, id)
    if not ok then error(f, 2) end
  end
  return patchFrame(f)
end

local OWN = { "BananaBank", "BananaPresence", "BananaActivity", "BB" }
function G.BBGetGlobal(name)
  local o = G[name]
  if type(o) == "table" and type(name) == "string" and o.SetScript then
    for i = 1, table.getn(OWN) do
      if string.sub(name, 1, string.len(OWN[i])) == OWN[i] then patchFrame(o) break end
    end
  end
  return o
end

-- 1.12: FauxScrollFrame_OnVerticalScroll(itemHeight, updateFunction) nutzt this/arg1; Forever: (self, offset, itemHeight, updateFunction)
function G.BBFauxScroll(itemHeight, updateFunction)
  return G.FauxScrollFrame_OnVerticalScroll(G.this, G.arg1, itemHeight, updateFunction)
end

function G.BBPlaySound(s)
  if type(s) == "number" then pcall(G.PlaySound, s) end
end

-- ---------------------------------------------------------------- Addon-Nachrichten
local registered = {}
local function registerPrefix(p)
  if registered[p] then return end
  registered[p] = true
  pcall(C_ChatInfo.RegisterAddonMessagePrefix, p)
end
registerPrefix("BBNK")   -- BananaBank
registerPrefix("BGLD")   -- BananaPresence / BananaActivity

shim("SendAddonMessage", function(prefix, msg, channel, target)
  registerPrefix(prefix)
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, prefix, msg, channel, target)
  if not ok then flog("SendAddonMessage Fehler: " .. tostring(res)) end
  return ok and res
end)

-- ---------------------------------------------------------------- Gilde
shim("GuildRoster", function() if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end end)

-- ---------------------------------------------------------------- Taschen / Items
local C = C_Container
shim("GetContainerNumSlots", function(bag) return C and C.GetContainerNumSlots(bag) or 0 end)
shim("GetContainerItemLink", function(bag, slot) return C and C.GetContainerItemLink(bag, slot) end)
shim("GetContainerItemInfo", function(bag, slot)
  local i = C and C.GetContainerItemInfo(bag, slot)
  if not i then return nil end
  -- 1.12: Textur, Anzahl, gesperrt, Qualitaet, lesbar
  return i.iconFileID, i.stackCount, i.isLocked, i.quality, i.isReadable, i.hasLoot, i.hyperlink
end)
shim("PickupContainerItem", function(bag, slot) return C.PickupContainerItem(bag, slot) end)
shim("SplitContainerItem", function(bag, slot, n) return C.SplitContainerItem(bag, slot, n) end)
shim("UseContainerItem", function(bag, slot, a, b) return C.UseContainerItem(bag, slot, a, b) end)
shim("GetBagName", function(bag) return C and C.GetBagName(bag) end)
-- Bank: neue Tab-Bank, die alte Plaetze-Logik gibt es nicht mehr (TODO Bank-Scan neu)
shim("GetNumBankSlots", function() return 0, false end)
shim("GetBankSlotCost", function() return 0 end)
shim("GetItemInfo", function(a) return C_Item.GetItemInfo(a) end)
shim("GetItemCount", function(a, b, c) return C_Item.GetItemCount(a, b, c) end)

-- ---------------------------------------------------------------- Post
-- 1.12: name, textur, anzahl, qualitaet, nutzbar; Forever: name, itemID, textur, anzahl, qualitaet, nutzbar
function G.BBGetInboxItem(index, j)
  local name, id, tex, count, quality, usable = G.GetInboxItem(index, j or 1)
  return name, tex, count, quality, usable
end

-- ---------------------------------------------------------------- Sonstiges
shim("GetAddOnMetadata", function(addon, field)
  if C_AddOns and C_AddOns.GetAddOnMetadata then return C_AddOns.GetAddOnMetadata(addon, field) end
end)
shim("IsAddOnLoaded", function(addon) return C_AddOns and C_AddOns.IsAddOnLoaded(addon) end)
shim("CursorHasItem", function() return G.GetCursorInfo and G.GetCursorInfo() == "item" end)

-- ---------------------------------------------------------------- Fehler sammeln (/bbfe)
local function isOurs(msg)
  msg = tostring(msg or "")
  return string.find(msg, "BananaBank", 1, true) or string.find(msg, "BananaForever", 1, true)
         or string.find(msg, "BananaPresence", 1, true) or string.find(msg, "BananaActivity", 1, true)
end
if G.seterrorhandler and G.geterrorhandler then
  local prev = G.geterrorhandler()
  G.seterrorhandler(function(msg)
    if isOurs(msg) then
      msg = tostring(msg)
      local key = string.sub(msg, 1, 300)
      local e = FE.errors[key]
      if e then e.n = e.n + 1 else FE.errors[key] = { n = 1, msg = msg, t = date and date("%H:%M:%S") or "" } end
    end
    if prev then return prev(msg) end
  end)
end

local win, edit
local function showText(text)
  if not win then
    local ok, f = pcall(origCreateFrame, "Frame", "BananaForeverErrWin", UIParent, "BackdropTemplate")
    win = ok and f or origCreateFrame("Frame", "BananaForeverErrWin", UIParent)
    win:SetWidth(640) win:SetHeight(460) win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    win:SetFrameStrata("DIALOG") win:EnableMouse(true)
    if win.SetBackdrop then
      win:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
    end
    local okc, cb = pcall(origCreateFrame, "Button", nil, win, "UIPanelCloseButton")
    if okc and cb then cb:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -4) end
    local oks, sc = pcall(origCreateFrame, "ScrollFrame", "BananaForeverErrScroll", win, "UIPanelScrollFrameTemplate")
    local parent = (oks and sc) or win
    if oks and sc then sc:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -34) sc:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -34, 18) end
    edit = origCreateFrame("EditBox", "BananaForeverErrEdit", parent)
    edit:SetMultiLine(true) edit:SetAutoFocus(false)
    if G.ChatFontNormal then edit:SetFontObject(G.ChatFontNormal) end
    edit:SetWidth(580) edit:SetHeight(400)
    if oks and sc then sc:SetScrollChild(edit) else edit:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -34) end
    edit:SetScript("OnEscapePressed", function() win:Hide() end)
  end
  local _, nl = string.gsub(text, "\n", "\n")
  edit:SetHeight(math.max(400, (nl + 2) * 14))
  edit:SetText(text)
  win:Show()
end

local function report()
  local out = { "== BananaForever " .. FE.version .. " Fehlerbericht ==" }
  local keys, n = {}, 0
  for k, e in pairs(FE.errors) do n = n + 1 keys[n] = e end
  table.sort(keys, function(a, b) return a.t < b.t end)
  out[table.getn(out) + 1] = n .. " verschiedene Fehler:"
  for i = 1, n do
    out[table.getn(out) + 1] = "[" .. keys[i].t .. "] x" .. keys[i].n .. "  " .. keys[i].msg
  end
  local sk = {}
  for ev in pairs(FE.skipped) do sk[table.getn(sk) + 1] = ev end
  out[table.getn(out) + 1] = ""
  out[table.getn(out) + 1] = "uebersprungene Ereignisse: " .. (table.getn(sk) > 0 and table.concat(sk, ", ") or "keine")
  out[table.getn(out) + 1] = ""
  out[table.getn(out) + 1] = "-- Protokoll --"
  for i = 1, table.getn(FE.log) do out[table.getn(out) + 1] = FE.log[i] end
  return table.concat(out, "\n")
end
FE.Report = report

G.SLASH_BBFE1 = "/bbfe"
G.SlashCmdList["BBFE"] = function(msg)
  if msg == "clear" then FE.errors = {} FE.log = {} DEFAULT_CHAT_FRAME:AddMessage("BananaForever: Fehlerliste geleert") return end
  showText(report())
end
