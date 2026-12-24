# BananaBankForever

Tests und Portierung der Banana-Addons (BananaBank u. a.) fuer den **OctoWoW-Forever-Client**.
Getrennt vom Haupt-Repo [BananaBank](https://github.com/BananaForge/BananaBank), das den 1.12er Client bedient.

## BananaForeverTest (Schritt 1: Diagnose und Gilden-Kommunikation)

Kleines Test-Addon, das in beiden Clients laeuft (gleiche Datei, erkennt den Client selbst).

Installation: Ordner `BananaForeverTest` nach `Interface/AddOns/` des jeweiligen Clients kopieren
(Forever: `_classic_beta_/Interface/AddOns/`). Fuer den 1.12er Client in der `.toc` `## Interface: 11200` setzen.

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

`BananaBank/Compat_Forever.lua` (erste Datei in der `.toc`, `## Interface: 16001`) bildet die 1.12-Schnittstellen nach:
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

### Dieselbe Ordner-Kopie im 1.12er Client
Alle Dateien laufen in Lua 5.0 und 5.1 (geprueft mit dem Lua-5.0.3-Compiler). Im 1.12er Client schaltet sich `Compat_Forever.lua` selbst ab.
Einzige Anpassung: die erste Zeile von `BananaBank.toc` im 1.12er Ordner auf `## Interface: 11200` setzen (oder im Addon-Menue
"Load out of date AddOns" anhaken). Im Forever-Ordner bleibt `## Interface: 16001`.

## BananaGuild (Forever-Fassung)

Ordner `BananaGuild/` ist die Forever-Fassung des Gildenmanagers BananaGuild (Stand 2.9.2 des 1.12er Repos
[BananaGuild](https://github.com/BananaForge/BananaGuild)). Sie wird **nicht von Hand gepflegt**, sondern aus dem 1.12er Code erzeugt:

    python3 tools/port_bananaguild.py <Pfad zum BananaGuild-Checkout>        # schreibt BananaGuild/ neu
    LUAC50=<Pfad zu luac 5.0.3> python3 tools/port_bananaguild.py <Pfad>     # dazu Lua-5.0-Parse-Test

Das Skript ersetzt `CreateFrame/getglobal/string.gfind/GetGuildRosterInfo` durch die `BB`-Wrapper und wendet ein paar gezielte Patches an
(jeder muss genau einmal passen, sonst bricht es ab). Von Hand gepflegt bleiben nur `BananaGuild/Compat_Forever.lua`
(dieselbe Datei wie bei BananaBank, die zuerst geladene Kopie gilt) und `BananaGuild/Guild_Forever.lua`.

Was angepasst ist:
* `.toc` mit `## Interface: 16001`, `Compat_Forever.lua` und `Guild_Forever.lua` zuerst.
* Gildenliste ueber `BBGuildRosterInfo` (Realm-Zusatz `-Realm` wird abgeschnitten), Absender von Addon-Nachrichten, Fluestern und Kanalnachrichten ebenso.
* Fehlende Funktionen als Shims, nur wenn sie fehlen: `GuildRoster`, `SendAddonMessage` (Prefix `BGLD`), `GuildInviteByName`/`GuildUninviteByName`,
  `SendWho`/`GetWhoInfo` (aus `C_FriendList`), `GetNumRaidMembers`, `GetNumAddOns`/`GetAddOnInfo`, Notiz setzen ueber `C_GuildInfo.SetNote`.
* Keine Blizzard-Funktion wird ersetzt: Einladen wird per `hooksecurefunc` mitgelesen, der Welt-Ping-Filter laeuft ueber
  `ChatFrame_AddMessageEventFilter`, der Rechtsklick-Eintrag "In Gilde einladen" ueber `Menu.ModifyMenu`.
* Minimap-Knopf mit den Massen des Forever-Clients.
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


## BananaLootline (Forever-Fassung)

Ordner `BananaLootline/` ist die Forever-Fassung des Gear- und Lootline-Planers BananaLootline (Stand 0.24.6 des 1.12er Repos
[BananaLootline](https://github.com/BananaForge/BananaLootline)). Wie BananaGuild wird sie **nicht von Hand gepflegt**, sondern erzeugt:

    python3 tools/port_bananalootline.py <Pfad zum BananaLootline-Checkout>        # schreibt BananaLootline/ neu
    LUAC50=<Pfad zu luac 5.0.3> python3 tools/port_bananalootline.py <Pfad>        # dazu Lua-5.0-Parse-Test
    cd BananaLootline && lua5.1 ../tools/test_forever_lootline.lua                  # Lauftest mit Forever-Stub

Von Hand gepflegt: `BananaLootline/Lootline_Forever.lua`. `Compat_Forever.lua` und `BananaPresence.lua` kopiert das Skript aus `BananaBank/`.

Was angepasst ist:
* `.toc` mit `## Interface: 16001`, `Compat_Forever.lua` und `Lootline_Forever.lua` zuerst.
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
