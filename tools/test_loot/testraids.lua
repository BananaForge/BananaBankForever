-- Alle Testraids im Forever-Stub durchspielen (math.randomseed wirft dort einen Fehler): lua5.1 testraids.lua
dofile("load.lua")
math.randomseed=function() error("attempt to call a nil value") end
GROUP.raid,GROUP.n=true,6
local n=0 local seen={} local function H(m) return m.."\n"..debug.traceback() end
local function try(l,f,...) local a={...} local ok,e=xpcall(function() return f(unpack(a)) end,H) if not ok and not seen[e:match("^[^\n]*")] then seen[e:match("^[^\n]*")]=1 n=n+1 print("FEHLER "..l..": "..e:sub(1,900)) end return ok end
local ALLF={} local function ev(e,a) for k,f in pairs(FRAMES) do if f.__events[e] and f.__scripts.OnEvent then try(e..k,f.__scripts.OnEvent,f,e,a) end end end
ev("ADDON_LOADED","BananaLoot") ev("ADDON_LOADED","BananaLootRaider") ev("PLAYER_LOGIN") ev("PLAYER_ENTERING_WORLD")
local function tick(s) for i=1,s*2 do _T=_T+.5 for k,f in pairs(TICKF) do if f.__shown and f.__scripts.OnUpdate then try("UPD",f.__scripts.OnUpdate,f,.5) end end end end
local n0=0 for i=1,20 do local b=_G["BananaLootTestPickBtn"..i] if b then n0=n0+1 end end print("Testraids:",n0)
for i=1,n0 do
  try("Start",function() BananaLoot_UI:StartTest(i) end) tick(14)
  local slots=table.getn(BananaLoot.testLootItems or {})
  print("Raid "..i,"testMode",tostring(BananaLoot.testMode),"Beute",slots,"vorbereitet",table.getn(BananaLoot_DB.preparedRaids or {}),"Code",BananaLoot_DB.preparedRaids and BananaLoot_DB.preparedRaids[1] and BananaLoot_DB.preparedRaids[1].code)
  -- jeden sichtbaren BananaLoot-Knopf einmal klicken (ohne Test-/Schliess-Knoepfe), danach Zeit laufen lassen
  for k,f in pairs(FRAMES) do if k:find("^BananaLoot") and not k:find("Test") and not k:find("Close") and f.__scripts.OnClick and f.__shown and CLICK then try("CLICK "..k,f.__scripts.OnClick,f,"LeftButton") end end
  tick(90)
  print("   nach 90 s Beute",table.getn(BananaLoot.testLootItems or {}))
  try("Ende",function() TICKF.BananaLootTestEndBtn=nil FRAMES.BananaLootTestEndBtn.__scripts.OnClick(FRAMES.BananaLootTestEndBtn) end) tick(2)
  print("   Ende: testMode",tostring(BananaLoot.testMode),"Sicherung weg",tostring(BananaLoot_DB.testBackup==nil))
end
try("echter Raid",function() local e=BananaLoot:SavePreparedRaid(nil,"Test","MC",{},{},{}) print("echter Raid, Code:",e.code) end)
for _,e in ipairs(ERRORS) do print("GEMELDET",e:sub(1,400)) n=n+1 end
print("Fehler:",n)
