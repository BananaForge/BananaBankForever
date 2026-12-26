-- 1.12-Stub fuer echtes Lua 5.0.3; protokolliert jeden Aufruf
TRACE={}; ERR={}; MISSING={}
local q=0
function tr(s) q=q+1 TRACE[q]=s end
local ids,idn={},0
local function show(v)
  local t=type(v)
  if t=="table" then if rawget(v,"__n") then return "<"..v.__n..">" end return "<table>" end
  if t=="function" then return "<fn>" end
  return tostring(v)
end
local NUM={GetWidth=100,GetHeight=20,GetStringWidth=50,GetLeft=10,GetRight=110,GetTop=100,GetBottom=80,GetScale=1,GetEffectiveScale=1,GetValue=0,GetVerticalScroll=0,GetVerticalScrollRange=0,GetID=0,GetAlpha=1,GetFrameLevel=1,NumLines=0,GetNumber=0,GetMinMaxValues=0,GetTextWidth=50,GetHorizontalScroll=0,GetFrameStrata="MEDIUM",GetCenter=50}
ALL={}
local cnt=0
function newObj(ft,name,parent)
  cnt=cnt+1
  local o={__n=(name or (ft..cnt)),__s={},__e={},__shown=true,__t="",__ft=ft}
  local M={}
  function M.SetScript(self,n,f) tr(o.__n..":SetScript "..n) o.__s[n]=f end
  function M.GetScript(self,n) return o.__s[n] end
  function M.RegisterEvent(self,e) tr(o.__n..":RegisterEvent "..e) o.__e[e]=true end
  function M.UnregisterEvent(self,e) o.__e[e]=nil end
  function M.UnregisterAllEvents(self) o.__e={} end
  function M.Show(self) tr(o.__n..":Show") local w=o.__shown o.__shown=true if not w and o.__s.OnShow then run(o,"OnShow") end end
  function M.Hide(self) tr(o.__n..":Hide") local w=o.__shown o.__shown=false if w and o.__s.OnHide then run(o,"OnHide") end end
  function M.IsShown() return o.__shown and 1 or nil end
  M.IsVisible=M.IsShown
  function M.SetText(self,v) tr(o.__n..":SetText "..show(v)) o.__t=tostring(v or "") end
  function M.GetText() return o.__t end
  function M.SetChecked(self,v) tr(o.__n..":SetChecked "..show(v)) o.__c=v end
  function M.GetChecked() return o.__c end
  function M.GetParent() return parent end
  function M.GetName() return name end
  function M.GetObjectType() return ft end
  function M.CreateTexture(self,n,l) tr(o.__n..":CreateTexture "..show(l)) local x=newObj("Texture",n,o) if n then _G[n]=x end return x end
  function M.CreateFontString(self,n,l,f) tr(o.__n..":CreateFontString "..show(l)) local x=newObj("FontString",n,o) if n then _G[n]=x end return x end
  function M.GetFont() return "Fonts\\FRIZQT__.TTF",12,"" end
  local sub={}
  setmetatable(o,{__index=function(t,k)
    if type(k)~="string" then return nil end
    if M[k] then return M[k] end
    if NUM[k] then local v=NUM[k] return function() return v end end
    if string.find(k,"^Get.*Texture$") or string.find(k,"^Get.*FontString$") or k=="GetScrollChild" then return function() if not sub[k] then sub[k]=newObj("Sub",nil,o) end return sub[k] end end
    if string.find(k,"^%u%l") then return function(self,a,b,c,d,e,f) tr(o.__n..":"..k.." "..show(a)..","..show(b)..","..show(c)..","..show(d)..","..show(e)..","..show(f)) end end
    return nil end})
  table.insert(ALL,o) return o
end
function run(o,n,a1,a2,a3,a4)
  local s,ev,x1,x2,x3,x4=this,event,arg1,arg2,arg3,arg4
  this=o if n~="OnEvent" then arg1,arg2,arg3,arg4=a1,a2,a3,a4 end
  local ok,e=xpcall(o.__s[n],function(m) return m.."\n"..debug.traceback() end)
  if not ok then table.insert(ERR,o.__n.." "..n.." "..tostring(event)..": "..e) end
  this,event,arg1,arg2,arg3,arg4=s,ev,x1,x2,x3,x4
end
function CreateFrame(ft,name,parent,tpl)
  tr("CreateFrame "..show(ft)..","..show(name)..","..show(parent)..","..show(tpl))
  local o=newObj(ft,name,parent)
  if name then _G[name]=o
    if tpl then for _,s in {"Text","ScrollBar","Icon","IconTexture","Count","NormalTexture","Button","Left","Middle","Right","Low","High","Thumb","Cooldown"} do _G[name..s]=newObj("Sub",name..s,o) end end end
  return o
end
UIParent=newObj("Frame","UIParent") WorldFrame=newObj("Frame","WorldFrame") Minimap=newObj("Minimap","Minimap") GameTooltip=newObj("GameTooltip","GameTooltip")
DEFAULT_CHAT_FRAME=newObj("Chat","DEFAULT_CHAT_FRAME") ChatFrame1=DEFAULT_CHAT_FRAME ChatFrameEditBox=newObj("EditBox","ChatFrameEditBox") ChatFrameEditBox.__shown=false
ItemRefTooltip=newObj("GameTooltip","ItemRefTooltip") ShoppingTooltip1=newObj("GameTooltip","ShoppingTooltip1") ShoppingTooltip2=newObj("GameTooltip","ShoppingTooltip2")
for _,n in {"ChatFontNormal","GameFontNormal","GameFontNormalSmall","GameFontHighlight","GameFontHighlightSmall","GameFontNormalLarge","GameFontDisable"} do _G[n]=newObj("Font",n) end
for _,n in {"MailFrame","SendMailFrame","MerchantFrame","TradeFrame","LootFrame","SendMailNameEditBox","InboxFrame","MinimapCluster","CharacterFrame","PaperDollFrame","InspectFrame"} do _G[n]=newObj("Frame",n) _G[n].__shown=false end
-- API
T0=1000 function GetTime() return T0 end time=function(t) if t then return os.time(t) end return 1800000000 end date=function(f,t) return os.date(f,t or 1800000000) end
math.randomseed(1) local rs=0 math.random=function(a,b) if not a then return .5 end return b and a or 1 end random=math.random math.randomseed=function() end
tinsert=table.insert tremove=table.remove getn=table.getn strlen=string.len strsub=string.sub strfind=string.find strlower=string.lower strupper=string.upper gsub=string.gsub format=string.format floor=math.floor ceil=math.ceil abs=math.abs max=math.max min=math.min mod=math.mod sqrt=math.sqrt sort=table.sort strbyte=string.byte strchar=string.char strrep=string.rep gfind=string.gfind
function getglobal(n) return _G[n] end function setglobal(n,v) _G[n]=v end
errh=function(m) table.insert(ERR,"handler: "..tostring(m)) end
function geterrorhandler() return errh end function seterrorhandler(f) end function debugstack() return "" end
function GetLocale() return "deDE" end function GetRealmName() return "Octo" end
function UnitName(u) if u=="player" then return "Lumihunt" end if type(u)=="string" and string.find(u,"^nameplate") then error("nameplate-Einheit im 1.12") end end
function UnitClass() return "Hunter","HUNTER" end function UnitLevel() return 60 end function UnitRace() return "Orc","Orc" end function UnitFactionGroup() return "Horde","Horde" end
SlashCmdList={} UISpecialFrames={} StaticPopupDialogs={} UIDROPDOWNMENU_MENU_LEVEL=1 CLASS_ICON_TCOORDS={} ChatTypeInfo=setmetatable({},{__index=function() return {r=1,g=1,b=1,id=1} end}) GuildMemberTextures={}
RAID_CLASS_COLORS=setmetatable({},{__index=function() return {r=1,g=1,b=1} end}) ITEM_QUALITY_COLORS=setmetatable({},{__index=function() return {r=1,g=1,b=1,hex="|cffffffff"} end})
UnitPopupButtons={} UnitPopupMenus={FRIEND={},PLAYER={},PARTY={},RAID={},SELF={}} NUM_CONTAINER_FRAMES=12 MAX_TRADE_ITEMS=7 NUM_CHAT_WINDOWS=1
function GetBuildInfo() return "1.12.1","5875","Sep 19 2006" end
function IsInGuild() return 1 end function GetGuildInfo() return "Bananenrepublik","Gildenmeister",0 end
local GN={"Lumihunt","Bob","Carla"}
function GetNumGuildMembers() return 3 end
function GetGuildRosterInfo(i) if GN[i] then return GN[i],"Gildenmeister",i-1,60,"Hunter","Molten Core","","",i<3 and 1 or nil,"" end end
function GuildControlGetNumRanks() return 3 end function GuildControlGetRankName(i) return "Rang"..i end
function GetGuildRosterLastOnline() return 0,0,3,2 end
function GetNumSkillLines() return 0 end function GetNumRaidMembers() return 0 end function GetNumPartyMembers() return 0 end
function GetMoney() return 12345 end function GetScreenWidth() return 1920 end function GetScreenHeight() return 1080 end
function GetItemInfo(i) return nil end function GetContainerNumSlots() return 0 end function GetNumFriends() return 0 end function GetNumWhoResults() return 0 end
function GetLootMethod() return "group" end function GetNumLootItems() return 0 end function GetItemQualityColor() return 1,1,1,"|cffffffff" end
function GetZoneText() return "Orgrimmar" end GetRealZoneText=GetZoneText GetSubZoneText=GetZoneText function GetGameTime() return 12,0 end
function GetCursorPosition() return 100,100 end function GetCVar(n) if n=="nameplateShowFriends" then error("CVar") end return "1" end function GetPlayerTradeMoney() return 0 end GetTargetTradeMoney=GetPlayerTradeMoney
function GetInventorySlotInfo() return 1,"tex" end function GetNumQuestLogEntries() return 0,0 end function GetNumTradeSkills() return 0 end function GetNumCrafts() return 0 end
function GetNumTalentTabs() return 0 end function GetNumAuctionItems() return 0,0 end function GetInboxNumItems() return 0 end function GetNumSpellTabs() return 0 end function GetChannelName() return 1,"world" end function GetChannelList() return 1,"world" end
function GetAddOnMetadata(a,b) return "1.0" end function GetCoinText() return "" end function CanGuildInvite() return 1 end function IsAddOnLoaded() return nil end function GetNumAddOns() return 0 end function UnitStat() return 1,1,0,0 end
function GetNumFactions() return 0 end function GetNumMacros() return 0,0 end function GetNumSavedInstances() return 0 end function UnitIsUnit() return nil end function GetFramerate() return 60 end function GetNetStats() return 0,0,50 end
for _,n in {"GetTradeSkillLine","GetCraftDisplaySkillLine","GetContainerItemLink","GetContainerItemInfo","GetInventoryItemLink","GetInventoryItemTexture","UnitExists","UnitIsPlayer","IsShiftKeyDown","IsControlKeyDown","IsAltKeyDown","CursorHasItem","GetGuildRosterMOTD","CanEditOfficerNote","CanViewOfficerNote","CanEditPublicNote","CanGuildPromote","CanGuildDemote","CanGuildRemove","IsGuildLeader","IsRaidLeader","IsRaidOfficer","IsPartyLeader","GetRaidRosterInfo","GetLootSlotLink","GetLootSlotInfo","GetMasterLootCandidate","GetTradePlayerItemLink","GetTradeTargetItemLink","GetInboxHeaderInfo","GetInboxItem","UnitAffectingCombat","UnitInRaid","UnitIsDead","UnitIsGhost","GetGuildRosterShowOffline","GetGuildRosterSelection","UnitIsConnected","GetBindingKey","UnitBuff","GetMouseFocus","GetItemIcon","GetRepairAllCost","UnitHealth","UnitHealthMax"} do _G[n]=_G[n] or function() return nil end end
for _,n in {"GuildRoster","SetGuildRosterShowOffline","SendAddonMessage","SendChatMessage","PlaySound","PlaySoundFile","ClearCursor","PickupContainerItem","SetMapToCurrentZone","TakeInboxItem","TakeInboxMoney","SendMail","StaticPopup_Show","StaticPopup_Hide","UIDropDownMenu_Initialize","UIDropDownMenu_SetWidth","UIDropDownMenu_SetText","UIDropDownMenu_AddButton","UIDropDownMenu_SetSelectedID","UIDropDownMenu_SetSelectedValue","UIDropDownMenu_JustifyText","ToggleDropDownMenu","CloseDropDownMenus","FauxScrollFrame_Update","FauxScrollFrame_OnVerticalScroll","FauxScrollFrame_SetOffset","PanelTemplates_SetTab","PanelTemplates_SetNumTabs","GuildPromoteByName","GuildDemoteByName","GuildUninviteByName","GuildInviteByName","GuildRosterSetPublicNote","ShowUIPanel","HideUIPanel","MailFrameTab_OnClick","ClickSendMailItemButton","SetItemRef","ChatFrame_OnEvent","JoinChannelByName","SendWho","SetWhoToUI","FriendsFrame_OnEvent","SetLootMethod","RandomRoll","QueryAuctionItems","AcceptTrade","UnitPopup_OnClick","UnitPopup_HideButtons","ContainerFrameItemButton_OnClick","ContainerFrameItemButton_OnEnter","ContainerFrame_Update","SetTooltipMoney","GameTooltip_SetDefaultAnchor","ReloadUI","GuildFrame_LoadUI","RequestTimePlayed","GameTooltip_OnLoad","ChatFrame_AddMessageEventFilter","ScrollFrame_OnLoad","ScrollingEdit_OnTextChanged","CheckInbox","PickupInventoryItem","TargetByName","InitiateTrade"} do local nn=n _G[n]=function(a,b,c,d,e) tr("API "..nn.." "..show(a)..","..show(b)..","..show(c)..","..show(d)..","..show(e)) end end
function FauxScrollFrame_GetOffset() return 0 end function UIDropDownMenu_GetSelectedValue() end function UIDropDownMenu_GetSelectedID() end
if HYBRID then C_ChatInfo={SendAddonMessage=function() error("C_ChatInfo benutzt") end,RegisterAddonMessagePrefix=function() error("C_ChatInfo benutzt") end} C_Timer={After=function() error("C_Timer benutzt") end}
  function GetBuildInfo() return "1.12.1","5875","Sep 19 2006",HYBRID~="nil" and tonumber(HYBRID) or nil end
  function hooksecurefunc() error("hooksecurefunc benutzt") end end
setmetatable(_G,{__index=function(t,k) MISSING[k]=(MISSING[k] or 0)+1 return nil end})
function UnitArmor() return 0,0,0,0,0 end UnitResistance=UnitArmor function UnitAttackPower() return 0,0,0 end UnitRangedAttackPower=UnitAttackPower function GetTalentInfo() end function GetFactionInfo() end function GetAddOnInfo() end function GetTalentTabInfo() end
for i=1,30 do _G["GameTooltipTextLeft"..i]=newObj("FontString","GameTooltipTextLeft"..i) end
