-- Lauftest im nachgebildeten 1.12er Client mit echtem Lua 5.0.3; protokolliert jeden Aufruf (Fenster, Texte, Nachrichten).
--   STUB=tools/test_112/stub.lua lua5.0 tools/test_112/drive.lua <Ordner mit den Addons> <-|nil|11200> <Ausgabe> Addon1 [Addon2 ...]
-- 2. Wert: "-" = reiner 1.12er Client; "nil"/"11200" = 1.12er Client mit C_ChatInfo (4. Rueckgabe von GetBuildInfo).
-- Vergleich: denselben Lauf mit dem Original-Repo und mit diesem Repo machen und <Ausgabe> vergleichen (diff).
local root,hy,out=arg[1],arg[2],arg[3]
local names={} for i=4,table.getn(arg) do table.insert(names,arg[i]) end
if hy~="-" then HYBRID=hy end
dofile(STUB or os.getenv("STUB"))
local realtr=TRACE
function fireEv(e,a1,a2,a3,a4) event,arg1,arg2,arg3,arg4=e,a1,a2,a3,a4
  local n=table.getn(ALL) for i=1,n do local o=ALL[i] if o.__e[e] and o.__s.OnEvent then event,arg1,arg2,arg3,arg4=e,a1,a2,a3,a4 run(o,"OnEvent") end end event,arg1,arg2,arg3,arg4=nil end
function tick(n,dt) for k=1,n do T0=T0+dt local c=table.getn(ALL) for i=1,c do local o=ALL[i] if o.__shown and o.__s.OnUpdate then run(o,"OnUpdate",dt) end end end end
for _,a in names do
  local base=string.gsub(a,"%-Raider","Raider")
  for l in io.lines(root.."/"..a.."/"..base..".toc") do l=string.gsub(l,"\r","") l=string.gsub(l,"\\","/")
    if string.find(l,"%.lua$") and string.sub(l,1,1)~="#" then
      local f,e=loadfile(root.."/"..a.."/"..l) if not f then table.insert(ERR,"PARSE "..e) else
      local ok,e2=xpcall(f,function(m) return m.."\n"..debug.traceback() end) if not ok then table.insert(ERR,"LOAD "..a.."/"..l..": "..e2) end end end end
  fireEv("ADDON_LOADED",base)
end
fireEv("VARIABLES_LOADED") fireEv("PLAYER_LOGIN") fireEv("PLAYER_ENTERING_WORLD") fireEv("GUILD_ROSTER_UPDATE") tick(80,0.5)
local keys={} for k in pairs(SlashCmdList) do if k~="BBFE" then table.insert(keys,k) end end table.sort(keys)
local shownSl={} 
for _,k in keys do for _,m in {"","help","config","scale","scale 1.5","show","sr","raid","settings"} do
  tr("### SLASH "..k.." "..m) local ok,e=xpcall(function() SlashCmdList[k](m) end,function(m) return m.."\n"..debug.traceback() end) if not ok then table.insert(ERR,"SLASH "..k.." '"..m.."': "..e) end end tick(6,0.5) end
-- alle Knoepfe einmal klicken
local n=table.getn(ALL) for i=1,n do local o=ALL[i] for _,h in {"OnEnter","OnLeave","OnClick","OnVerticalScroll","OnValueChanged","OnMouseWheel"} do if o.__s[h] and h~="OnClick" or (h=="OnClick" and o.__s[h] and CLICK~=false) then tr("### "..o.__n.." "..h) run(o,h,h=="OnClick" and "LeftButton" or 1) end end end
for _,e in {"BANKFRAME_OPENED","MAIL_SHOW","MAIL_INBOX_UPDATE","AUCTION_HOUSE_SHOW","MERCHANT_SHOW","TRADE_SHOW","TRADE_CLOSED","LOOT_OPENED","LOOT_CLOSED","RAID_ROSTER_UPDATE","PARTY_MEMBERS_CHANGED","MERCHANT_CLOSED","AUCTION_HOUSE_CLOSED","MAIL_CLOSED","BANKFRAME_CLOSED","TRADE_SKILL_SHOW","CHAT_MSG_SYSTEM"} do tr("### EV "..e) fireEv(e,"x") tick(4,0.5) end
fireEv("CHAT_MSG_WHISPER","+","Bob") fireEv("CHAT_MSG_GUILD","hallo","Bob") tick(10,0.5)
local f=io.open(out,"w") for _,l in TRACE do f:write((string.gsub(l,"\n","\\n")).."\n") end f:close()
f=io.open(out..".err","w") for _,l in ERR do f:write(l.."\n") end f:close()
f=io.open(out..".miss","w") local mk={} for k in pairs(MISSING) do table.insert(mk,tostring(k)) end table.sort(mk) for _,k in mk do f:write(k.."\n") end f:close()
print(table.getn(names).." Addons, Trace "..table.getn(TRACE)..", Fehler "..table.getn(ERR)..", BB_FOREVER="..tostring(rawget(_G,"BB_FOREVER"))..", SlashCmds "..table.getn(keys))
