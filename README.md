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
