# Prompt: Banana-Addon fuer den OctoWoW-Forever-Client portieren

Du portierst ein 1.12-Addon (Lua 5.0, Turtle/OctoWoW) so, dass derselbe Ordner im 1.12er Client UND im OctoWoW-Forever-Client laeuft.
Referenz: Repo BananaForge/BananaBankForever, Ordner `BananaBank/`, vor allem `Compat_Forever.lua`, `Bank.lua`, `Prices.lua`, `UI_Lotse.lua`.
Arbeite auf einem eigenen Branch/Repo, nie auf dem 1.12-Hauptrepo. Antworte auf Deutsch. Teste mit Stubs, schreibe aber auch Diagnosebefehle, weil das Spiel nur der Nutzer hat.

## Der Client
- Forever = moderner Mainline-Client (Build 2026.12.19), Lua 5.1, `## Interface: 16001`, Ordner `_classic_beta_/Interface/AddOns`. `<Addon>_Mainline.toc`/`_Camelot.toc` mit 16001, `<Addon>.toc` bleibt 11200 fuer den 1.12er Client (`tools/sync_addons.py`). 12.0-Regeln: "secret values", strenges Taint.
- Erkennung: `C_ChatInfo ~= nil` UND 4. Rueckgabe von `GetBuildInfo()` > 12000. `C_ChatInfo` allein reicht nicht: ein 1.12er Client kann es auch mitbringen.

## Grundregeln fuer den gemeinsamen Code
1. Jede Datei muss in Lua 5.0 UND 5.1 parsen (kein `#`, kein `...` im Ausdruck, kein `select`). Lua-5.0.3-Compiler selbst bauen (lua.org/ftp/lua-5.0.3.tar.gz) und `luac -p` ueber alle Dateien laufen lassen.
2. `Compat_Forever.lua` steht als ERSTE Datei in der `.toc`. Im 1.12er Client macht sie nur Durchreicher (BBCreateFrame = CreateFrame usw.).
3. Nie in bestehende Globals oder Bibliotheken schreiben (tinsert, format, floor, table.*, string.*, math.*): sonst wird Blizzards Code "tainted by <Addon>" ("attempt to compare ... secret number value"). Nur fehlende Namen anlegen.
4. Nie Blizzard-Funktionen ersetzen (SendMail, TakeInboxItem, SetItemRef, ChatFrame_OnEvent, ContainerFrame_Update, GameTooltip.SetBagItem, SendChatMessage ...). Stattdessen `hooksecurefunc`, `ChatFrame_AddMessageEventFilter`, `HookScript`. Eigene Wrapper-Namen mit Praefix: BBCreateFrame, BBGetGlobal, BBPlaySound, BBGetInboxItem, BBgfind, BBFauxScroll, BBClickMail, BBMailTab, BBFLog. Blizzards eigene Frames nie patchen.
5. Handler: Forever ruft `(self, event, ...)` auf, kein `this/event/arg1`. Loesung: BBCreateFrame patcht SetScript/HookScript pro eigenem Frame und setzt `this`, `event`, `arg1..arg9` als Globals (und stellt sie danach wieder her). `frame:GetScript("OnClick")()` muss `this` auf den Frame setzen.
6. Im Kampf/bei Bosskaempfen sind Chat- und Addon-Texte "secret": string.sub/find werfen Fehler. Event-Handler ueberspringen, wenn `issecretvalue(arg1..4)`. Chat-Filter ebenfalls pruefen.
7. Unbekannte Events werfen bei RegisterEvent einen Fehler: per pcall registrieren. Fehlen in Forever: PLAYERBANKBAGSLOTS_CHANGED, AUCTION_ITEM_LIST_UPDATE, AUCTION_OWNED_LIST_UPDATE, CRAFT_SHOW, CRAFT_UPDATE, TRADE_SKILL_UPDATE.
8. Fehlersuche: `/bbfe` (eigener Fehlersammler per seterrorhandler, Fenster zum Kopieren, Protokoll `BBFLog`), plus `/bbfe bank|mail|ah|ahtest <id>|ahbrowse <name>|ahwatch`. Der Nutzer kopiert den Text zurueck.

## Lua/API-Unterschiede
- `string.gfind` existiert als Fehler-Attrappe ("renamed to string.gmatch") -> eigener Name `BBgfind = string.gmatch`. `math.randomseed` wirft: in pcall. table.getn, mod, getglobal, strsplit, hooksecurefunc existieren.
- `SendAddonMessage`/`RegisterAddonMessagePrefix` global fehlen: `C_ChatInfo.SendAddonMessage` / `RegisterAddonMessagePrefix`. Nur registrierte Prefixe werden empfangen (BBNK, BGLD registrieren). Sender ohne Realm (gleicher Realm), sonst "Name-Realm" kuerzen.
- Addon-Nachrichten: max. 255 Bytes. Laengere Nachrichten vom 1.12er Client kommen in Forever NICHT an (verworfen), vom Forever-Client werden sie abgeschnitten. Alles in Teile < 200 Bytes aufteilen (Transfer-Mechanismus mit B~/D~). Sonderzeichen (~ : , ; | " Umlaute Euro) kommen unveraendert an.
- UI_INFO_MESSAGE: Forever (arg1 = Typ, arg2 = Text), 1.12: arg1 = Text.
- GetItemInfo: Forever liefert die Gegenstandsstufe als 4. Wert und die Textur als Datei-ID (Zahl): Shim auf 1.12-Reihenfolge (name, link, quality, minLevel, type, subtype, stack, equip, texture); Icons als "#<ID>" speichern, bekannte Namen aus Bestaenden uebernehmen. Item-IDs weichen bei einzelnen Items ab (Shadowgem 41311 statt 1210, Malachite 81030 statt 774) -> Namensabgleich als Fallback.
- GetContainerItemInfo liefert eine Tabelle (iconFileID, stackCount, isLocked, quality, hyperlink, itemID); Shim gibt die 1.12-Werte zurueck. GuildRoster -> C_GuildInfo.GuildRoster. GetGuildRosterInfo: 17 Werte, die ersten 8 wie in 1.12 (name, rank, rankIndex, level, class, zone, note, officernote).
- Fehlende Funktionen (Shims noetig): GetContainer*/GetBagName/PickupContainerItem/UseContainerItem (C_Container), GetItemInfo/GetItemCount (C_Item), GetNumBankSlots/GetBankSlotCost (C_Bank), GetAddOnMetadata (C_AddOns), GetNumQuestLogEntries/GetQuestLogTitle (C_QuestLog), GetNumSkillLines (C_SkillInfo), QueryAuctionItems & Co (C_AuctionHouse).

## UI
- `SetBackdrop` nur mit Template `BackdropTemplate` (BBCreateFrame haengt es bei Frames automatisch an, ausser GameTooltip; Fallback ohne Template bei Fehler).
- Template fehlt: OptionsCheckButtonTemplate (-> UICheckButtonTemplate). Vorhanden: FauxScrollFrameTemplate, UIPanelScrollFrameTemplate, UIDropDownMenuTemplate, UIPanelButtonTemplate, UIPanelCloseButton, InputBoxTemplate, UICheckButtonTemplate, ChatConfigCheckButtonTemplate, OptionsSliderTemplate, GameTooltipTemplate.
- Texturen: nur Layer BACKGROUND/BORDER/ARTWORK/OVERLAY/HIGHLIGHT (LOW/HIGH -> mappen). `tex:SetTexture(r,g,b,a)` -> `SetColorTexture`. `SetGradientAlpha` entfaellt -> `SetGradient(orient, CreateColor(...), CreateColor(...))` (min = unten).
- `FauxScrollFrame_OnVerticalScroll(self, offset, itemHeight, fn)` (1.12: nur itemHeight, fn) -> Wrapper BBFauxScroll (nutzt this/arg1).
- Geometrie: Haendlerfenster hat keinen breiten Zierrand (Anbau-Fenster rechts mit +4/-8 statt -30/-14, eine Ebene hoeher). Minimap-Knopf: Rahmen 50x50, Symbol 19x19 bei (6,-6), Abstand = Minimap:GetWidth()/2 + 10. UIParent-Skalierung ca. 0.71 bei 1080p.
- Alle Hooks, die Blizzard-Funktionen ersetzten, im Forever-Zweig abschalten oder auf hooksecurefunc umstellen.

## Taschen und Bank
- Bag-IDs: Rucksack 0, Taschen 1-4, Reagenz 5, Charakter-Bank-Tabs 6-14 (Tab 6 = Hauptbank "Turtle bank", 24 Plaetze; 7.. = Bankfaecher), Account-Bank 15-23, Schluesselbund -1 (!). `C_Bank.FetchNumPurchasedBankTabs(0)`, `FetchNextPurchasableBankTabData(0).tabCost` (naechster Platz, 50g = 500000 beim 5.), Max 9 Tabs. Mapping 1.12 -> Forever: -1 -> 6, 5..12 -> k+2 (Shims fuer GetContainer*/Pickup/Split/Use, GetBagName ueber ContainerIDToInventoryID, SetBagItem-Tooltip). 
- Tooltip-Scan (Bindung, Klassen) funktioniert (GameTooltipTemplate, SetBagItem mit realer Bag-ID, TextLeftN lesbar).

## Post
- Klassische Post-API existiert global: SendMail, GetInboxNumItems, GetInboxHeaderInfo (15 Werte, die ersten 13 wie 1.12), TakeInboxItem(i, j), TakeInboxMoney, AutoLootMailItem, SetSendMailCOD/Money, GetSendMailItem(i), ClearSendMail.
- GetInboxItem(i, j) liefert zusaetzlich die itemID als 2. Wert (name, itemID, texture, count, quality, canUse) -> BBGetInboxItem. Bis zu 12 Anhaenge (ATTACHMENTS_MAX_SEND), Felder `SendMailAttachment1..12` (statt SendMailItemButton). `ClickSendMailItemButton(slot)` braucht den Platz (BBClickMail(index or 1)). Reiter "Senden": `MailFrameTab2:Click()` (BBMailTab).
- Beim Absenden fragt der Client "This character might be someone you don't know. Really send X these items?" (StaticPopup). Fuer Lieferungen des Addons automatisch bestaetigen: sichtbares StaticPopup1..4, Text enthaelt den Empfaengernamen, dann `StaticPopup_OnClick(popup, 1)`; abschaltbar (`/bb mailconfirm off`).
- Mitschnitt von TakeInboxItem/TakeInboxMoney/AutoLootMailItem/SendMail ueber hooksecurefunc (Brief ist im Post-Hook noch lesbar).

## Handel
- Events wie in 1.12 (TRADE_SHOW, TRADE_ACCEPT_UPDATE, TRADE_CLOSED). Partner: `UnitName("NPC")`. GetTradePlayerItemInfo/GetTradeTargetItemInfo/GetPlayerTradeMoney/GetTargetTradeMoney funktionieren. Abschluss: UI_INFO_MESSAGE (arg2 == ERR_TRADE_COMPLETE) kommt NACH TRADE_CLOSED, Items sind dann erst kurz danach aus den Taschen (1 s warten, dann pruefen).
- Items einlegen: `ClearCursor(); PickupContainerItem(bag, slot); ClickTradeButton(1..6)`. Annehmen kann der Addon-Code nicht (muss der Nutzer klicken). Geld: `SetTradeMoney(copper)`.
- Gegenueber finden: Ziel, party1-4, raid1-40, nameplate1-40 (Plaketten befreundeter Spieler sind aus: kurz `SetCVar("nameplateShowFriends","1")`, 0.7 s warten, zuruecksetzen), `TargetByName(name, true)`; dann `TargetUnit`, `CheckInteractDistance(unit, 2)`, `InitiateTrade(unit)`.

## Auktionshaus (C_AuctionHouse, AuctionFrame fehlt, Fenster = AuctionHouseFrame)
- Namenssuche: `C_AuctionHouse.SendBrowseQuery({ searchString = name, sorts = {{ sortOrder = 0, reverseSort = false }}, filters = {}, itemClassFilters = {} })`. Zusaetzliche minLevel/maxLevel/filters (aus dem Blizzard-Fenster abgeschrieben) liessen alle Treffer verschwinden. Antwort: Ereignis AUCTION_HOUSE_BROWSE_RESULTS_UPDATED, `GetBrowseResults()` (itemKey{itemID,itemLevel,...}, minPrice, totalQuantity), bei Bedarf RequestMoreBrowseResults.
- Angebote: `SendSearchQuery(itemKey, {{sortOrder=4,reverseSort=false},{sortOrder=3,reverseSort=false}}, false)`. Massenware -> COMMODITY_SEARCH_RESULTS_UPDATED(itemID), `GetNumCommoditySearchResults`/`GetCommoditySearchResultInfo(id,i).unitPrice`; Einzelitems -> ITEM_SEARCH_RESULTS_UPDATED(itemKey), `GetItemSearchResultInfo(key,i).buyoutAmount`. Kupfer-Werte (SupportsCopperValues).
- Drosselung: vor jeder Anfrage `IsThrottledMessageSystemReady()`, nach Antwort kommt AUCTION_HOUSE_THROTTLED_SYSTEM_READY. Eine unbeantwortete Anfrage blockiert alles; nach Aufhaengen half nur Client-Neustart. Etwa 0,8 s Abstand. "Nicht gefunden" erst speichern, wenn spaeter ein Treffer beweist, dass das AH antwortet; nach 10 leeren Suchen abbrechen.
- Einstellen: `ItemLocation:CreateFromBagAndSlot(bag, slot)`; Massenware (GetItemKeyInfo(key).isCommodity) `PostCommodity(loc, 2 (=24h), qty, unitPrice)`, sonst `PostItem(loc, 2, qty, bid, buyout)`; Pfand `CalculateCommodityDeposit(id, 2, qty)` / `CalculateItemDeposit(loc, 2, qty)`. Moegliche Hardware-Event-Pflicht: Fallback auf Klick-Modus (ADDON_ACTION_FORBIDDEN erkennen).

## Vorgehen
1. Compat-Schicht kopieren/erweitern, Forever-TOCs mit `tools/sync_addons.py` erzeugen, Dateien mit sed auf BB-Wrapper umstellen (CreateFrame -> BBCreateFrame, getglobal -> BBGetGlobal, PlaySound -> BBPlaySound, string.gfind -> BBgfind, FauxScrollFrame_OnVerticalScroll -> BBFauxScroll).
2. Lua-5.0-Parse-Test + Stub-Tests (Forever-Stub: C_ChatInfo, Handler mit self/event, kein this/arg1).
3. Dem Nutzer Testschritte nennen, `/bbfe` auswerten, schrittweise nachziehen (Laden -> Sync -> Fenster -> Funktionen).
4. Nie auf dem 1.12-Haupt-Repo veroeffentlichen, bevor der Nutzer es freigibt.

## Gilden-Funktionen (aus der Portierung von BananaGuild)
- `GetGuildRosterInfo` liefert in Forever den Namen mit `-Realm` und 17 Werte (der 17. ist die GUID). Eigener Wrapper `BBGuildRosterInfo` schneidet den Realm ab.
- Absender von `CHAT_MSG_ADDON`, `CHAT_MSG_WHISPER`, `CHAT_MSG_CHANNEL` koennen ebenfalls `Name-Realm` sein: fuer Vergleiche mit der eigenen Figur und der Gildenliste kuerzen, angeschrieben wird mit dem vollen Namen.
- Einladen: `GuildInviteByName` fehlt, `C_GuildInfo.Invite(name)` nutzen (Shim). Mitlesen von Einladungen nur per `hooksecurefunc(C_GuildInfo, "Invite", ...)`.
- Rechtsklick-Menue im Chat: `UnitPopupButtons/UnitPopupMenus` und `UnitPopup_OnClick` nicht anfassen. Neues Menue-System: `Menu.ModifyMenu("MENU_UNIT_PLAYER", function(owner, root, ctx) root:CreateButton(text, fn) end)`, `ctx.name`/`ctx.unit`.
- /who: `C_FriendList.SendWho(query)`, `SetWhoToUi`, `GetNumWhoResults`, `GetWhoInfo(i)` (Tabelle mit `fullName`, `fullGuildName`, `level`, `raceStr`, `classStr`, `area`).
- Gruppe: `GetNumRaidMembers`/`GetNumPartyMembers` fehlen (`IsInRaid`, `GetNumGroupMembers`, `GetNumSubgroupMembers`), `GetRaidRosterInfo` gibt es.
- Addon-Liste: `GetNumAddOns`/`GetAddOnInfo` jetzt unter `C_AddOns`.
- Welche Gilden-Funktionen (Befoerdern, Degradieren, Entfernen, Notiz, Rechte `CanGuild*`) es in Forever noch gibt, steht in der Ausgabe von `/bgfe` (BananaGuild).
- Beitraege in oeffentliche Kanaele (`SendChatMessage(msg, "CHANNEL", nil, id)`): von einem Zeitgeber gesendet kommt die Nachricht im Forever-Client nicht an, obwohl der Aufruf keinen Fehler wirft
  (Beobachtung bei BananaGuild: "Gesendet: 2 Posts", im Kanal nichts). Annahme: nur Klick/Tastendruck (Hardware-Ereignis) darf in oeffentliche Kanaele senden. Immer das Echo
  (`CHAT_MSG_CHANNEL` vom eigenen Namen) pruefen und sonst auf Klick-Modus ausweichen. Gilden-/Fluesterchat und Addon-Nachrichten sind davon nicht betroffen.

## Loot-Funktionen (aus der Portierung von BananaLoot, noch nicht im Spiel bestaetigt)
- Ereignisse `RAID_ROSTER_UPDATE`/`PARTY_MEMBERS_CHANGED` heissen jetzt `GROUP_ROSTER_UPDATE`; `Compat_Forever.lua` (ab 0.8.0) leitet ein abgelehntes altes Ereignis dorthin um, der Handler bekommt weiter den alten Namen.
- `GetNumRaidMembers`/`GetNumPartyMembers`/`IsRaidLeader`/`IsPartyLeader` fehlen (Shims ueber `IsInRaid`, `GetNumGroupMembers`, `GetNumSubgroupMembers`, `UnitIsGroupLeader`); `GetRaidRosterInfo` gibt es, Namen koennen `-Realm` tragen.
- Beute: Methode kann als Zahl (`Enum.LootMethod`, `C_PartyInfo.GetLootMethod`) kommen, `GetLootSlotInfo` liefert `icon, name, menge, waehrungsID, qualitaet, ...` (1.12: `icon, name, menge, qualitaet`), `GetMasterLootCandidate(slot, index)`, `GiveMasterLoot(slot, index)`. Kein globales Ersetzen: eigene `BL`-Wrapper.
- Eigene Eintraege in `StaticPopupDialogs` vermeiden (Taint): eigenes Dialogfenster (`BLPopupShow`).
- `PlaySound` nimmt Zahlen (`SOUNDKIT`), Namen werden ignoriert; `UISpecialFrames` existiert weiter.
- Kanal-Beitraege per Zeitgeber werden blockiert (siehe Gilden-Funktionen): Echo pruefen, sonst beim naechsten Klick/Tastendruck mitsenden.
- Fenster-Vorlage `UIPanelScrollBarTemplate` (Schieberegler neben eigenen Listen) fehlt eventuell: Rueckfall auf einen einfachen senkrechten `Slider`.


## Aus der Portierung von BananaLootline
- Auswahlmenues (UIDropDownMenu): Eintraege werden als `func(button, arg1, arg2, checked)` aufgerufen, `this` ist nicht gesetzt. Port-Regel:
  `info.func = function()` -> `function(btn) local this = btn or this;` (im 1.12er Client ist `btn` nil, dann gilt das globale `this`).
- `GetInventorySlotInfo("RangedSlot")`/`("AmmoSlot")` kann im modernen Client einen Fehler werfen: Wrapper mit festen 1.12-Nummern (0-19).
- Item-Tooltips: nicht `GameTooltip.SetHyperlink = ...` ersetzen, sondern `hooksecurefunc(GameTooltip, "SetHyperlink", fn)` und den Link
  per `GameTooltip:GetItem()` holen; Zuruecksetzen ueber `GameTooltip:HookScript("OnHide", fn)`.
- `GetTalentTabInfo` kann (wie in neueren Classic-Clients) eine Nummer voranstellen: `id, name, beschreibung, icon, punkte`.
- Ruf: `GetNumFactions/GetFactionInfo` -> `C_Reputation.GetNumFactions/GetFactionDataByIndex(i)` (Tabelle mit name, reaction, isHeader).
- Eigene Fehler: die zuerst geladene `Compat_Forever.lua` sammelt nur Fehler mit BananaBank/BananaGuild im Text. Ein weiteres Addon haengt
  sich selbst in `seterrorhandler` ein (Kette) und legt seine Fehler zusaetzlich in `BananaForever.errors` ab.
- Gilden-Raenge: `C_GuildInfo.Promote/Demote` aus Addon-Code (auch im Klick) -> `ADDON_ACTION_FORBIDDEN` (geschuetzt). Weg: `SecureActionButtonTemplate` mit `type=macro`, `macrotext="/gdemote Name"`; der Spieler klickt den Knopf selbst. `RegisterForClicks("LeftButtonUp","LeftButtonDown")`, Attribute nur ausserhalb des Kampfes setzen.
- Client-Erkennung: `C_ChatInfo` allein reicht nicht (ein 1.12er Client kann es mitbringen und bekam dann die Forever-Fassung samt 125 %-Skalierung). Forever = `C_ChatInfo` UND 4. Rueckgabewert von `GetBuildInfo()` (Interface-Nummer) > 12000; der 1.12er Client liefert nur 3 Werte. In allen `Compat_Forever.lua` und `*_Forever.lua` als `isForeverClient()`; `BB.FOREVER` in BananaBank/Comm.lua folgt `BB_FOREVER`.
- `math.randomseed` ist in Forever gesperrt und wirft einen Fehler: nur mit `pcall(math.randomseed, ...)` aufrufen.
- `UnitName`, `UnitClass`, `UnitIsDead` usw. fremder Einheiten (Ziel, Gruppe, Namensplaketten) koennen in Forever "geheime Werte" sein. Vergleichen, Nachschlagen in Tabellen und `if` werfen dann Fehler. Loot/Raider: `BLUnitName`, `BLUnitClass`, `BLUnitFlag` benutzen; sonst vorher `issecretvalue` pruefen.
- Sichere Knoepfe (`SecureActionButtonTemplate`) laufen je nach CVar `ActionButtonUseKeyDown` beim Druecken ODER Loslassen. `RegisterForClicks` nur mit der passenden Haelfte und `useOnKeyDown` setzen; einen Knopf, der sich in `PostClick` selbst sperrt, sonst nie auf beides hoeren lassen.
