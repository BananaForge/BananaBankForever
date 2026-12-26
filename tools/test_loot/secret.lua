-- Ziel-/Gruppennamen als "geheime Werte" (Forever im Kampf): kein Zugriff darf einen Fehler werfen. lua5.1 secret.lua
dofile("load.lua")
local function bad() error("Zugriff auf geheimen Wert", 2) end
local SECRET = setmetatable({}, { __index = bad, __concat = bad, __eq = bad, __lt = bad, __call = bad })
issecretvalue = function(v) return rawequal(v, SECRET) end
local fails = 0
local function H(m) return m .. "\n" .. debug.traceback() end
local function try(l, f) local ok, e = xpcall(f, H) if not ok then fails = fails + 1 print("FEHLER " .. l .. ": " .. e:sub(1, 500)) end end
local function ev(e, a) for k, f in pairs(FRAMES) do if f.__events[e] and f.__scripts.OnEvent then try(e .. " " .. k, function() f.__scripts.OnEvent(f, e, a) end) end end end
ev("ADDON_LOADED", "BananaLoot") ev("ADDON_LOADED", "BananaLootRaider")
GROUP.raid, GROUP.n = true, 6
local orig, seen = UnitName, 0
local keep = { UnitExists = UnitExists, UnitCanAttack = UnitCanAttack, UnitIsPlayer = UnitIsPlayer, UnitIsDead = UnitIsDead }
UnitExists = function() return true end UnitCanAttack = function() return true end
UnitIsPlayer = function() return false end UnitIsDead = function() return false end
-- Tabellen im echten Client weisen geheime Schluessel ab
BananaLoot:FindBossByUnit("x")
local idx = BananaLoot.rlIndex
BananaLoot.rlIndex = setmetatable({}, { __index = function(_, k) if issecretvalue(k) then error("secret key") end return idx[k] end })
for pass = 1, 2 do
  UnitName = function(u) if u == "player" then return orig(u) end seen = seen + 1 return SECRET end
  if pass == 2 then UnitIsPlayer = function() return SECRET end UnitIsDead = UnitIsPlayer UnitCanAttack = UnitIsPlayer end
  ev("PLAYER_TARGET_CHANGED") ev("TRADE_ACCEPT_UPDATE", 1) ev("RAID_ROSTER_UPDATE") ev("GROUP_ROSTER_UPDATE") ev("LOOT_OPENED")
end
if seen == 0 then fails = fails + 1 print("FEHLER: UnitName nie abgefragt") end
-- Gegenprobe: mit lesbarem Namen wird der Boss weiter erkannt
UnitName = function(u) if u == "player" then return orig(u) end return "Ragnaros" end
UnitIsPlayer = function() return false end UnitIsDead = UnitIsPlayer UnitCanAttack = function() return true end
local raid, boss = BananaLoot:FindBossByUnit(BLUnitName("target"))
if not boss then fails = fails + 1 print("FEHLER: Ragnaros nicht erkannt") end
print("geheime Namen abgefragt: " .. seen .. ", Boss mit Namen: " .. tostring(boss and boss.key))
print(fails == 0 and "== ALLE OK" or ("== FEHLER: " .. fails))
