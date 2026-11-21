# HunterPilot

Persönliches Jäger-Addon für WoW Forever (Interface 16001). HunterPilot öffnet sich über das Jäger-Symbol an der Minimap oder über die Begleiteranzeige. Rechtsklick auf die Minimap öffnet die Einstellungen. Die Sprache folgt dem WoW-Client (Deutsch/Englisch).

- **Begleiter** zeigt Stufe, EP, fehlende EP, den zuletzt beobachteten Zuwachs, die EP seit dem Rufen oder Zurücksetzen, Loyalität, Zufriedenheit und freie Trainingspunkte. Die Hochrechnung startet erst nach einer Minute. Beim Pet-Wechsel startet eine neue Messung. Die Loyalität zeigt den Rang und, falls der Client den Rang eindeutig liefert, den nächsten Rang.
- **Fähigkeiten** zeigt das aktuelle Begleiter-Zauberbuch und passende Ränge mit Level und Trainingspunkten. „Nächste Ränge“ lässt sich per Klick auf „Alle Ränge“ umstellen. Öffne im Spiel einmal „Tierausbildung“, damit HunterPilot deine bekannten Ränge erfasst. Bei Zähmfähigkeiten zeigt ein Klick bis zu drei passende Fundorte, soweit sie in der Referenz stehen. Klick auf einen Fundort setzt einen Wegpunkt.
- **Fernkampf** liest Waffe, Munition und ausgerüsteten Köcher oder Beutel. Es zeigt die stärkste bekannte Munition in den Taschen, die nächste Munitionsstufe und passende Beutel-Upgrades. Unter „Günstigster erfasster Nachkauf“ vergleicht es beobachtete Händlerpreise und den letzten verfügbaren Auctionator-Preis auf 1.000 Schuss. Öffne einen Munitionshändler, um erstmals dessen Angebote einzulesen.
- **Einstellungen** schalten die Begleiteranzeige und das Minimap-Symbol ein oder aus. Zum Verschieben zuerst die Begleiteranzeige entriegeln. `/hpilot` öffnet das Fenster auch bei ausgeblendeten Anzeigen.

## Installation

`dist/HunterPilot-0.1.0.zip` entpacken und den Ordner `HunterPilot` in den Ordner `_forever_/Interface/AddOns` kopieren. HunterPilot startet bei Jägern. Auctionator und TomTom sind freiwillig.

## Daten und Grenzen

EP-Zuwächse sind Änderungen zwischen zwei lesbaren Client-Werten. Ein Wert kann mehrere Ereignisse umfassen. Bei Datenlücken lässt HunterPilot den unbekannten Zuwachs aus. Vorhersagen für den nächsten Loyalitätsrang können aus den verfügbaren Clientwerten nicht berechnet werden.

Lehrmöglichkeiten und Munition beziehen sich auf die eingebundene Referenz. Neue Forever-Ränge, seltene Munition, Dropraten und Zugangsvoraussetzungen können davon abweichen. Händlerpreise sind zuletzt beobachtete Angebote. Anzeigen, Einstellungen und Beobachtungen bleiben lokal in den WoW-SavedVariables.

## Entwicklung

`lua5.1 tests/run.lua` startet die Tests mit nachgebildeten WoW-Schnittstellen. `python tools/build.py` erstellt das Addon-ZIP. `python tools/build.py --check` gleicht es mit den Quellen ab. Die [Datenquellen](DATA_SOURCES.md) dokumentieren Lizenz und Revision der Referenz.
