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
