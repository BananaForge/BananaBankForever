# BananaBankForever

Tests und Portierung der Banana-Addons (BananaBank u. a.) fuer den **OctoWoW-Forever-Client**.
Getrennt vom Haupt-Repo [BananaBank](https://github.com/BananaForge/BananaBank), das den 1.12er Client bedient.

## Stand: ein Ordner je Addon fuer beide Clients

Die sechs Ordner `BananaBank`, `BananaCraft`, `BananaGuild`, `BananaLoot`, `BananaLootRaider`, `BananaLootline` laufen **unveraendert** im 1.12er
und im Forever-Client. Spaeter (erst nach Test in beiden Clients und Freigabe) kommen sie in ihre Original-Repos.

* **Erkennung (ueberall gleich):** Forever = `C_ChatInfo` vorhanden UND Interface-Nummer (4. Rueckgabe von `GetBuildInfo()`) > 12000. Sonst 1.12: nur Durchreicher, keine Skalierung.
* **TOC:** `<Addon>.toc` hat Interface 11200 (1.12er Client), `<Addon>_Mainline.toc` und `<Addon>_Camelot.toc` haben 16001 (Forever). Von Hand wird nur `<Addon>.toc` geaendert.
* **Gemeinsame Datei:** `BananaBank/Compat_Forever.lua` ist die Vorlage, alle anderen Ordner enthalten dieselbe Kopie.
* **Nach jeder Aenderung:** `python3 tools/sync_addons.py` (kopiert Compat, erzeugt die Forever-TOCs, prueft die Dateilisten; `--check` prueft nur, `LUAC50=...` mit Lua-5.0-Parse-Test). Die `port_*.py` rufen es selbst auf.
* **1.12-Test:** `tools/test_112/` laedt die Addons in echtem Lua 5.0 und protokolliert jeden Aufruf zum Vergleich mit dem Original-Repo.

## BananaForeverTest (Schritt 1: Diagnose und Gilden-Kommunikation)

Kleines Test-Addon, das in beiden Clients laeuft (gleiche Datei, erkennt den Client selbst).

Installation: Ordner `BananaForeverTest` nach `Interface/AddOns/` des jeweiligen Clients kopieren
(Forever: `_classic_beta_/Interface/AddOns/`).

| Befehl | Zweck |
|---|---|
| `/bbft` | Diagnose: vorhandene APIs, Frame-Templates, Events, Gilden-Roster; Fenster zum Kopieren |
| `/bbft send [text]` | Ping an die Gilde (Prefix `BBFT`); andere Clients mit dem Addon antworten mit PONG |
| `/bbft long [n]` | Nachricht mit n Zeichen Nutzlast und Pruefsumme (z. B. 250, 400) |
| `/bbft chars` | Sonderzeichen-Test (`~ : , ; | "` und Umlaute) |
| `/bbft log` | Protokoll (Events, Haken, empfangene Nachrichten) |
| `/bbft echo on/off` | automatisches PONG |

Das Addon liest `BBNK` (BananaBank-Sync) nur mit und sendet nie darauf.
Ablauf: Im Forever-Client `/bbft`, Briefkasten/Bank/AH oeffnen, nochmal `/bbft`, Text kopieren. Parallel `/bbft send` hin und her.

## BananaBank (Forever-Testkopie)

Ordner `BananaBank/` ist eine Arbeitskopie des 1.12er BananaBank (Stand 3.30.0 plus 3.31.0-Aenderung),
an der alles fuer den Forever-Client entwickelt wird. Das Haupt-Repo `BananaBank` bleibt davon unberuehrt.

3.31.0: lange Hallo-Nachricht `H~` (ca. 490 Bytes) wird zusaetzlich als Transfer in Teilen unter 200 Bytes gesendet,
weil der Forever-Client Addon-Nachrichten ueber 255 Bytes verwirft. Die alte `H~` bleibt fuer aeltere 1.12er Clients.

Test im 1.12er Client: `Comm.lua`, `Core.lua`, `BananaBank.toc` aus `BananaBank/` ueber die Test-Installation kopieren, `/reload`.
Spaetere Aenderungen fuer Forever (Kompatibilitaetsschicht, `BackdropTemplate`, `C_Container` usw.) landen nur hier.

## Forever-Stufe 1: BananaBank laedt und empfaengt (Kompatibilitaetsschicht)

`BananaBank/Compat_Forever.lua` (erste Datei in der `.toc`) bildet die 1.12-Schnittstellen nach:
`this/event/arg1..9` in Handlern, `table.getn`/`string.gfind`/`mod`, `SendAddonMessage` und Prefix-Registrierung (BBNK, BGLD),
`GuildRoster`, Taschen-/Item-Funktionen ueber `C_Container`/`C_Item`, `BackdropTemplate` fuer alle Fenster,
Zeichenschichten, unbekannte Ereignisse (werden uebersprungen statt Fehler zu werfen).
Blizzard-Funktionen, die es noch gibt, werden nicht ueberschrieben (Taint); im BananaBank-Code heissen sie jetzt
`BBCreateFrame`, `BBGetGlobal`, `BBPlaySound`, `BBGetInboxItem` (im 1.12er Client einfache Durchreicher).
Aus dem Forever-Client heraus gilt: Absender `Name-Realm` wird auf `Name` gekuerzt.

**Noch nicht portiert (kommt in den naechsten Stufen):** Bank-Scan (neue Tab-Bank, `C_Bank`), Briefkasten-Versand
(`ClickSendMailItemButton` mit Slot), Auktionshaus (`C_AuctionHouse`), Questlog/Berufe (`C_QuestLog`, `C_SkillInfo`).
Diese Funktionen sind im Forever-Client vorerst ohne Wirkung oder liefern leere Werte.

### Test im Forever-Client
1. Ordner `BananaBank/` aus diesem Repo nach `_classic_beta_/Interface/AddOns/BananaBank` kopieren (kein altes BananaBank daneben).
2. `/console scriptErrors 1`, einloggen. Lua-Fehler erscheinen im Fehlerfenster.
3. `/bbfe` zeigt gesammelte BananaBank-Fehler und uebersprungene Ereignisse in einem Fenster zum Kopieren (`/bbfe clear` leert).
4. Erwartet: Das Addon laedt, `/bb` antwortet, nach kurzer Zeit kommen die Bestaende der Bank-Chars per Gildenkanal an (`/bb status`).
5. Fehlertext aus `/bbfe` kopieren und schicken.

### Ein Ordner fuer beide Clients
Alle Dateien laufen in Lua 5.0 und 5.1 (geprueft mit dem Lua-5.0.3-Compiler). Im 1.12er Client schaltet sich `Compat_Forever.lua` selbst ab.
Die Interface-Nummer waehlt der Client ueber die Dateinamen: der 1.12er Client liest nur `BananaBank.toc` (`## Interface: 11200`),
der Forever-Client bevorzugt `BananaBank_Mainline.toc` / `BananaBank_Camelot.toc` (`## Interface: 16001`). Der Ordner kann also
unveraendert in beide Clients kopiert werden. Nach Aenderungen an der Dateiliste `python3 tools/sync_addons.py` ausfuehren.

## BananaLoot und BananaLoot Raider (Forever-Fassung)

Ordner `BananaLoot/` (Masterloot, Soft-Reserve, SR+; Stand 3.76 des 1.12er Repos [BananaLoot](https://github.com/BananaForge/BananaLoot)) und
`BananaLootRaider/` (Begleit-Addon fuer Raider; Stand 1.19, Repo [BananaLoot-Raider](https://github.com/BananaForge/BananaLoot-Raider)).
Beide werden wie BananaGuild **nicht von Hand gepflegt**, sondern aus dem 1.12er Code erzeugt:

    python3 tools/port_bananaloot.py <Pfad BananaLoot> <Pfad BananaLoot-Raider>
    LUAC50=<Lua-5.0-Pruefer> python3 tools/port_bananaloot.py <Pfad BananaLoot> <Pfad BananaLoot-Raider>   # dazu Lua-5.0-Parse-Test

Das Skript stellt den Code auf die `BB`-/`BL`-Wrapper um (jede gezielte Aenderung muss genau einmal passen, sonst bricht es ab). Von Hand gepflegt:
`tools/Loot_Forever.lua` (wird in beide Ordner kopiert) und `BananaBank/Compat_Forever.lua` (Compat-Schicht, ebenfalls in beide kopiert).

Was angepasst ist:
* `.toc`: `Compat_Forever.lua` und `Loot_Forever.lua` zuerst; Daten bleiben in `BananaLoot_DB` / `BananaLootRaider_DB`.
* Gruppe: `GetNumRaidMembers`/`GetNumPartyMembers`/`IsRaidLeader`/`IsPartyLeader` als Shims; `GetRaidRosterInfo` -> `BLRaidRoster` (Realm abgeschnitten).
  Die alten Ereignisse `RAID_ROSTER_UPDATE`/`PARTY_MEMBERS_CHANGED` werden (Compat 0.8.0) auf `GROUP_ROSTER_UPDATE` umgeleitet, der Handler sieht weiter den alten Namen.
* Beute: `GetLootMethod`/`SetLootMethod` -> `BLGetLootMethod`/`BLSetLootMethod` (Zahl-Methode und `C_PartyInfo` werden auf die 1.12-Werte abgebildet),
  `GetLootSlotInfo` -> `BLLootSlotInfo` (Qualitaet steht in Forever an anderer Stelle), `GetMasterLootCandidate` -> `BLMasterCandidate`.
* Chat/Addon-Nachrichten: `SendChatMessage`/`SendAddonMessage` -> `BLSendChat`/`BLSendAddon` (Prefix `BananaLoot` wird beim Laden angemeldet, Absender ohne `-Realm`,
  Nachrichten ueber 255 Bytes werden nicht gesendet). Der Testlauf von BananaLoot ersetzt keine globalen Funktionen mehr, sondern setzt `BL_ChatHook`/`BL_AddonHook`.
* Sounds: `PlaySound("Name")` -> `BLPlaySound` (ueber `SOUNDKIT`).
* Rueckfrage-Dialoge: eigenes Fenster statt `StaticPopupDialogs` (Eintraege in Blizzards Tabelle wuerden Blizzards Popup-Code "tainten"); gleiche Schnittstelle.
* Shift-Klick auf ein Gegenstandsicon fuegt den Link ins Chat-Eingabefeld (`BLChatInsert`), Scrollleisten ueber `BLCreateSlider` (Rueckfall ohne `UIPanelScrollBarTemplate`).
* **LFM im Weltkanal:** Beitraege in oeffentliche Kanaele sendet Forever nur bei Klick/Tastendruck. Der Start-Knopf sendet direkt; ein Zeitgeber-Beitrag wird am fehlenden Echo
  erkannt und geht ab dann beim naechsten Klick in die Spielwelt bzw. der naechsten Bewegungs-/Fertigkeitstaste mit raus (wie bei der Gildensuche von BananaGuild). `/blfe auto` beginnt wieder bei "direkt senden".
* Diagnose: `/blfe` (Fenster zum Kopieren): Gruppe, Beute-Funktionen (roh und umgerechnet), Kanal-Modus, Prefix, dazu das `/bbfe`-Protokoll.

**Noch nicht im echten Forever-Client getestet** (nur mit einem Forever-Stub: `tools/test_loot/`, `lua5.1 scen.lua` im Ordner; laedt beide Addons, simuliert Raid, Beute-Fenster,
Fluestern von `Name-Realm`, Roll, Vergabe, Roll-Sync zum Raider, Dialoge, LFM). Besonders unsicher, bitte zuerst pruefen und `/blfe` zurueckschicken:
1. **Meister-Plunderer:** Forever liefert bei `GetLootMethod` evtl. keine Ziel-IDs. Dann gilt der Gruppenleiter als Meister-Plunderer (siehe `/blfe`, Abschnitt Beute).
2. **Vergabe:** `GiveMasterLoot(slot, index)` mit den Namen aus `GetMasterLootCandidate(slot, i)`, nur bei offenem Beute-Fenster.
3. **Ansagen:** `RAID`/`RAID_WARNING`/`PARTY`-Nachrichten (Roll-Ansagen) kommen aus Zeitgebern; laut Doku nur oeffentliche Kanaele sind gesperrt. `SAY` als Ansage-Kanal koennte gesperrt sein.
4. **Rolls lesen:** im Kampf sind Chattexte "geheim" und werden uebersprungen (Compat). Rolls ausserhalb des Kampfes sollten gelesen werden.
5. Der Erkennungstext der Roll-Meldung und die ID-Abweichungen einzelner Items (siehe `FOREVER_PORTING.md`) betreffen vor allem den Namensabgleich.

### Test im Forever-Client
1. Ordner `BananaLoot/` (Masterloot) und/oder `BananaLootRaider/` (Raider) nach `_classic_beta_/Interface/AddOns/` kopieren (Ordnernamen genau so, wegen der Logo-Pfade).
2. `/console scriptErrors 1`, einloggen. `/bl` bzw. das Raider-Fenster oeffnen.
3. `/blfe` zeigt die Diagnose zum Kopieren, `/bbfe` die gesammelten Fehler. Beides zurueckschicken.
4. Mit einem zweiten Client (1.12er BananaLoot/Raider) pruefen, ob Roll-Sync und SR-Code ankommen.

## BananaGuild (Forever-Fassung)

Ordner `BananaGuild/` ist die Forever-Fassung des Gildenmanagers BananaGuild (Stand 2.9.2 des 1.12er Repos
[BananaGuild](https://github.com/BananaForge/BananaGuild)). **Seit 2.9.3 wird sie direkt in diesem Ordner weiterentwickelt** (das Port-Skript bricht ab, wenn der Zielordner neuer ist).
2.9.3: Eintrittsdaten der Neulinge (auch geschaetzte "ca.") werden unter den Offizieren abgeglichen (Nachrichten `JQ`/`J`): echtes Datum vor geschaetztem,
sonst das fruehere; so zeigt der Neuling Check ueberall dieselbe Liste. Bis 2.9.2 wurde sie aus dem 1.12er Code erzeugt:

    python3 tools/port_bananaguild.py <Pfad zum BananaGuild-Checkout>        # schreibt BananaGuild/ neu
    LUAC50=<Pfad zu luac 5.0.3> python3 tools/port_bananaguild.py <Pfad>     # dazu Lua-5.0-Parse-Test

Das Skript ersetzt `CreateFrame/getglobal/string.gfind/GetGuildRosterInfo` durch die `BB`-Wrapper und wendet ein paar gezielte Patches an
(jeder muss genau einmal passen, sonst bricht es ab). Von Hand gepflegt bleibt nur `BananaGuild/Guild_Forever.lua`
(`Compat_Forever.lua` ist die Kopie aus `BananaBank/`).

Was angepasst ist:
* `.toc`: `Compat_Forever.lua` und `Guild_Forever.lua` zuerst.
* Gildenliste ueber `BBGuildRosterInfo` (Realm-Zusatz `-Realm` wird abgeschnitten), Absender von Addon-Nachrichten, Fluestern und Kanalnachrichten ebenso.
* Fehlende Funktionen als Shims, nur wenn sie fehlen: `GuildRoster`, `SendAddonMessage` (Prefix `BGLD`), `GuildInviteByName`/`GuildUninviteByName`,
  `SendWho`/`GetWhoInfo` (aus `C_FriendList`), `GetNumRaidMembers`, `GetNumAddOns`/`GetAddOnInfo`, Notiz setzen ueber `C_GuildInfo.SetNote`.
* Keine Blizzard-Funktion wird ersetzt: Einladen wird per `hooksecurefunc` mitgelesen, der Welt-Ping-Filter laeuft ueber
  `ChatFrame_AddMessageEventFilter`, der Rechtsklick-Eintrag "In Gilde einladen" ueber `Menu.ModifyMenu`.
* Minimap-Knopf mit den Massen des Forever-Clients.
* **Fenster-Skalierung (nur Forever):** Die Top-Level-Dialoge von BananaGuild (Hauptfenster, Stand, Raid nachtragen, Raider, Statistik, Inaktive, Notiz, Befoerdern/Aendern, Support) laufen wie bei BananaBank mit 125 %. `/bgd scale 1.4` (0.8-1.6) bzw. `/bgd scale reset`; Wert in `BananaGuildDB.uiScale`. Die Tabelle `SCALED` in `Compat_Forever.lua` ordnet jedem Fenster seine gespeicherte Variable zu; Toasts, Menues und Tracker bleiben unskaliert, skalierte Fenster sind an den Bildschirm geklemmt.
* **Rang aendern (Befoerdern/Degradieren):** Bestaetigt im echten Client: `C_GuildInfo.Promote/Demote` sind fuer Addons gesperrt (`ADDON_ACTION_FORBIDDEN`, auch bei echtem Klick). Darum erscheint pro Rangaenderung EIN Fenster mit je einem **sicheren Knopf pro Rangschritt** (Schritt 1 von n ...; nur der naechste ist klickbar, geklickte werden grau, am Ende schliesst das Fenster) (`SecureActionButtonTemplate`, Makrotext `/gpromote Name` bzw. `/gdemote Name`, eine Zeile je Knopf; mehrere Zeilen in einem Makro fuehrt der Client nicht aus): der Klick fuehrt den Gildenbefehl ueber Blizzards sicheren Weg aus (`BBRankMacro` in `Guild_Forever.lua`). Danach prueft BananaGuild per Gildenliste, ob der Zielrang erreicht ist. Ungetestet im echten Client; Entfernen (`C_GuildInfo.Uninvite`) und Notizen sind vermutlich genauso gesperrt.
* **Gildensuche, Standard-Modus:** Fenster zum Anklicken (`popup`): zu jedem faelligen Beitrag oeffnet sich ein Fenster, ein Klick auf "Jetzt posten" sendet ihn. Umschalten mit `/bgfe mode popup|hook|auto` (hook = beim naechsten Klick/Taste, auto = automatisch senden und pruefen).
* **Gildensuche (Beitraege in /4, /5 ...):** Bestaetigt im echten Client: ein Beitrag, den der Zeitgeber sendet, wird blockiert
  (`ADDON_ACTION_BLOCKED: BananaGuild`), ein Klick darf senden. `Guild_Forever.lua` prueft nach jedem Beitrag, ob er im Kanal erscheint (Echo als `CHAT_MSG_CHANNEL`)
  und arbeitet in drei Stufen (`db.foreverClickPost`):
  1. *nil*: automatisch senden und pruefen.
  2. `"hook"`: blockiert, dann wartet der Beitrag und geht **beim naechsten Klick in die Spielwelt oder bei der naechsten Bewegungs-/Sprung-/Fertigkeitstaste** mit raus
     (Mitlesen per `hooksecurefunc` auf `MoveForwardStart`, `UseAction`, `CameraOrSelectOrMoveStart` ... und `WorldFrame:OnMouseDown`; nichts wird ersetzt).
     Mit "Im Kampf nicht posten" bleibt er im Kampf liegen. OctoWoW hat dieses Vorgehen erlaubt.
  3. `"popup"`: kommt auch das nicht an, erscheint zu jedem Beitrag ein Fenster, ein Klick auf "Jetzt posten" sendet ihn.
  "Jetzt einmal posten" und `/bgd post` senden direkt (sind Klicks). `/bgfe` zeigt Modus, Haken, Zahl der mitgesendeten Beitraege und die letzte Pruefung, `/bgfe auto` beginnt wieder bei Stufe 1.
* Im Kampf/bei Bossen "geheime" Chat-Werte werden uebersprungen (macht `Compat_Forever.lua` fuer alle Ereignisse).

Nicht in Forever nutzbar: der Reiter "Raids & Teilnehmer" und der Raider Check zaehlen Raids aus dem **BananaLoot**-Verlauf, BananaLoot gibt es nur im 1.12er Client.
Alles andere (Addons & Analytics, Gildensuche mit "Unser Stand", Scanner, Texte, Mitglieder & Twinks, Aktivitaet, Verlauf, Einstellungen) ist umgesetzt, aber
noch **nicht im echten Forever-Client getestet** (nur mit einem Forever-Stub: Lua 5.1, `this`/`arg1` gibt es nicht, `string.gfind` wirft einen Fehler,
`SetBackdrop` nur mit Template, Handler bekommen `(self, event, ...)`).

### Test im Forever-Client
1. Ordner `BananaGuild/` nach `_classic_beta_/Interface/AddOns/BananaGuild` kopieren (der Ordnername muss `BananaGuild` heissen, wegen der Logo-Pfade).
2. `/console scriptErrors 1`, einloggen. `/bgd` oeffnet das Fenster.
3. `/bgfe` zeigt eine Diagnose zum Kopieren: Client-Version, Gilde, Rohwerte der ersten Gildenliste-Zeilen, welche Funktionen es gibt
   (`GuildPromote`, `GuildRosterSetPublicNote`, `CanGuildPromote` ...), Rechte, registrierte Prefixe, dazu der Fehlerbericht von `/bbfe`.
4. `/bgd selftest` (Reiter Einstellungen unten rechts) prueft API, Gilde, Kanaele, Texte.
5. Mit einem zweiten Client (1.12er BananaGuild) pruefen, ob Presence/Aktivitaet/Daten ankommen (`/bgd who`, `/bgd activity`).
6. Text aus `/bgfe` und `/bbfe` zurueckschicken.

## BananaCraft (Forever-Fassung)

Ordner `BananaCraft/` ist die Forever-Fassung des Gilden-Rezeptkatalogs (Stand 3.1.0, mit Gildenbank-Reiter). Er wird **nicht von Hand gepflegt**, sondern aus dem 1.12er Repo erzeugt:

    python3 tools/port_bananacraft.py <Pfad zum BananaCraft-Checkout>

(`LUAC50=<luac 5.0.3>` setzen fuer den Lua-5.0-Parse-Test; jeder Patch muss genau einmal passen, sonst bricht das Skript ab.)
Von Hand gepflegt sind nur `BananaCraft/BananaCraft_Forever.lua` und die gemeinsame `Compat_Forever.lua` (liegt identisch in `BananaBank/`, `BananaGuild/`, `BananaCraft/`).

Was die Forever-Schicht macht:
- **Berufsfenster:** BananaCraft scannt weiter mit `GetNumTradeSkills`/`GetTradeSkillInfo`/... Gibt es die im Forever-Client nicht, werden sie aus `C_TradeSkillUI` nachgebaut (nur gelernte Rezepte, Reagenzien aus `GetRecipeSchematic`). Zusaetzlich scannt das Addon beim Ereignis `TRADE_SKILL_LIST_UPDATE`.
- **Sammelberufe (Bergbau/Kraeuterkunde):** `GetNumSkillLines`/`GetSkillLineInfo` aus `GetProfessions`/`GetProfessionInfo`.
- Dropdown-Menues (andere Argumentreihenfolge), Fluestern ueber die Eingabezeile, Gildenliste ohne Realm, Absender `Name-Realm`, Minimap-Knopf mit den Forever-Massen, Shift-Klick-Link ins Suchfeld per `hooksecurefunc`.
- Das Symbol der Rezepte wird in Forever nicht mitgespeichert (nur Dateinummern, die ein 1.12er Client nicht darstellen kann).
- Gildenbank-Reiter: braucht die Forever-Fassung von BananaBank (`BananaBank:GetStock()`).

Test im Forever-Client: Ordner `BananaCraft/` nach `_classic_beta_/Interface/AddOns/` kopieren, `/console scriptErrors 1`, einloggen.
1. `/bc` oeffnet den Katalog.
2. Berufsfenster oeffnen, dann `/bcfe`: Diagnose-Fenster zum Kopieren (vorhandene Funktionen von `C_TradeSkillUI`, Beispielrezepte mit Reagenzien, Fertigkeiten). **Diesen Text zurueckschicken**, falls das Scannen nicht klappt.
3. `/bc scan` bzw. `/bc rescan` und `/bc debug` zeigen, was gescannt wurde. Fehler sammelt `/bbfe`.

## BananaLootline (Forever-Fassung)

Ordner `BananaLootline/` ist die Forever-Fassung des Gear- und Lootline-Planers BananaLootline (Stand 0.24.8 des 1.12er Repos
[BananaLootline](https://github.com/BananaForge/BananaLootline)). Wie BananaGuild wird sie **nicht von Hand gepflegt**, sondern erzeugt:

    python3 tools/port_bananalootline.py <Pfad zum BananaLootline-Checkout>        # schreibt BananaLootline/ neu
    LUAC50=<Pfad zu luac 5.0.3> python3 tools/port_bananalootline.py <Pfad>        # dazu Lua-5.0-Parse-Test
    cd BananaLootline && lua5.1 ../tools/test_forever_lootline.lua                  # Lauftest mit Forever-Stub

Von Hand gepflegt: `BananaLootline/Lootline_Forever.lua`. `Compat_Forever.lua` und `BananaPresence.lua` kopiert das Skript aus `BananaBank/`.

Was angepasst ist:
* `.toc`: `Compat_Forever.lua` und `Lootline_Forever.lua` zuerst.
* `CreateFrame/getglobal/string.gfind` -> `BBCreateFrame/BBGetGlobal/BBgfind` (Handler mit `this`/`arg1`, `BackdropTemplate`).
* Item-Tooltip: 1.12 ersetzt `GameTooltip.SetHyperlink/SetBagItem/SetInventoryItem/SetLootItem/Hide`. In Forever nur `hooksecurefunc` und
  `HookScript("OnHide")`, der Link kommt aus `GameTooltip:GetItem()` (kein Taint).
* Auswahlmenues (Spezialisierung, Quellen, Statgewichte, Werte-Kaesten): Forever ruft `func(button)` statt `this` zu setzen.
* `GetInventorySlotInfo` -> `BLLSlotInfo`: unbekannte alte Platznamen (`RangedSlot`, `AmmoSlot`) werfen im neuen Client einen Fehler, dann gilt die 1.12-Nummer.
* Talente (`BLLGetTalentTabInfo`, auch mit vorangestellter Nummer), Ruf (`C_Reputation`), Addon-Liste (`C_AddOns`) in 1.12-Reihenfolge.
* Charakterwerte-Kaesten mit `pcall` (moegliche "geheime" Kampfwerte), Minimap-Knopf mit den Forever-Massen.

Noch **nicht im echten Forever-Client getestet** (nur mit dem Forever-Stub). Unsicher sind vor allem: Talenterkennung (sonst Spezialisierung
im Fenster waehlen), Waffenfertigkeiten (`GetNumSkillLines`), das Lehrerfenster (Extras-Lasche) und ob die Tooltip-Zeilen des neuen Clients
(z. B. "+5 Agility") so aussehen wie in 1.12. Gegenstaende mit abweichender Item-ID im Forever-Client werden in der eingebauten Datenbank nicht gefunden.

### Test im Forever-Client
1. Ordner `BananaLootline/` nach `_classic_beta_/Interface/AddOns/BananaLootline` kopieren (der Ordnername muss `BananaLootline` heissen, wegen der Bilder).
2. `/console scriptErrors 1`, einloggen. Die Lademeldung endet mit `Forever /bllfe`.
3. `/bll` oeffnet das Fenster, "Upgrades suchen" starten, `/bll selftest`.
4. `/bllfe` zeigt eine Diagnose zum Kopieren (Strg+A, Strg+C): Client, Lootline-Fehler, Talente roh und gelesen, Ausruestungsplaetze,
   Tooltip-Zeilen und gelesene Werte des ersten angelegten Gegenstands, Zustand der Suche, vorhandene Funktionen, dazu der Bericht von `/bbfe`.
5. Text aus `/bllfe` zurueckschicken.
