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

### Ein Ordner fuer beide Clients
Alle Dateien laufen in Lua 5.0 und 5.1 (geprueft mit dem Lua-5.0.3-Compiler). Im 1.12er Client schaltet sich `Compat_Forever.lua` selbst ab.
Die Interface-Nummer waehlt der Client ueber die Dateinamen: der 1.12er Client liest nur `BananaBank.toc` (`## Interface: 11200`),
der Forever-Client bevorzugt `BananaBank_Mainline.toc` / `BananaBank_Camelot.toc` (`## Interface: 16001`). Der Ordner kann also
unveraendert in beide Clients kopiert werden. Nach Aenderungen an der Dateiliste `tools/sync_toc.sh` ausfuehren.
