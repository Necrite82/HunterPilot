# HunterPilot

Persönliches Jäger-Addon für WoW Forever (Interface 16001). HunterPilot öffnet sich über das Jäger-Symbol an der Minimap oder über die Begleiteranzeige. Rechtsklick auf die Minimap öffnet die Einstellungen. Die Sprache folgt dem WoW-Client (Deutsch/Englisch).

- **Begleiter** zeigt Stufe, EP, fehlende EP, den zuletzt beobachteten Zuwachs, die EP seit dem Rufen oder Zurücksetzen, Loyalität, Zufriedenheit und freie Trainingspunkte. Die Zufriedenheit hat drei sichtbare Stufen: unglücklich, zufrieden und glücklich. Die Hochrechnung startet erst nach einer Minute. Beim Pet-Wechsel startet eine neue Messung. Die Loyalität zeigt den Rang und, falls der Client den Rang eindeutig liefert, den nächsten Rang.
- **Fähigkeiten** trennt Voraussetzungen und Lernquelle je Rang. Wechsle per Schaltfläche zwischen „Nächste Ränge“ und „Alle Ränge“. Öffne einmal „Tierausbildung“, damit HunterPilot erfasst, welche Ränge dein Jäger kennt. Bei Zähmfähigkeiten steht die ungefähre Stufe des niedrigsten bekannten Lehrtiers am Rang. „Lehrtiere anzeigen“ blendet bis zu drei Tiere ein. „Auf Karte zeigen“ öffnet ihren Fundort über der aktuellen Ansicht.
- **Lernplan** vergleicht das Zauberbuch des Begleiters mit den bekannten Rängen seiner Familie bis zu seiner aktuellen Stufe. „Begleiter merken“ speichert diesen Stand für die Zeit im Stall. Der Plan trennt bekannte Jägerränge, Begleitertrainer und Lehrtiere. Kann ein Tier mehrere fehlende Ränge beibringen, bündelt der Plan sie unter einem Kartenpunkt.
- **Pet-Empfehlungen** vergleicht deinen aktuellen Begleiter mit Familien für Tank, Schaden und PvP. Jede Familie zeigt eine passende Fähigkeit und bekannte Zähmorte. Zähmbare Tiere im aktuellen Gebiet werden bevorzugt. Tipps sind nach Einsatzzweck gewichtet und keine feste Rangliste für jedes Talent-Setup.
- **Wildtier-Tooltips** zeigen die Zähmfähigkeiten bekannter Tiere im Spiel und an Fundorten in HunterPilot. Bei erkannten Wildtieren ohne Referenzränge erscheint ein Hinweis. Jeder Rang wird getrennt für deinen Jäger und aktiven Begleiter geprüft. Öffne „Tierausbildung“, um neu erlernte Jägerränge einzulesen. Die Anzeige lässt sich in den Einstellungen abschalten.
- **Aufholguide** zeigt den Stufenabstand zum Jäger, prüft das aktuelle Ziel und vergleicht zwei Durchgänge anhand der gemessenen Begleiter-EP pro Minute. Das Mini-Fenster zeigt die Prognose bis zur nächsten Stufe, sobald eine EP-Messung vorliegt.
- **Fernkampf** liest Waffe, Munition und ausgerüsteten Köcher oder Beutel. Es zeigt die stärkste bekannte Munition in den Taschen, die nächste Munitionsstufe und passende Beutel-Upgrades. Unter „Günstigster erfasster Nachkauf“ vergleicht es beobachtete Händlerpreise und den letzten verfügbaren Auctionator-Preis auf 1.000 Schuss. Beträge erscheinen in Gold, Silber und Kupfer. Öffne einen Munitionshändler, um erstmals dessen Angebote einzulesen.
- **Herstellbare Munition** ergänzt den AH-Scanpreis und den Status deiner Ingenieurskunst. Mit geöffnetem Berufsfenster zeigt HunterPilot die mögliche Anzahl an Herstellungen, wenn der Client sie liefert. Erlernte Rezepte lassen sich direkt öffnen. Für unbekannte Rezepte öffnet ein Klick die hinterlegte Lernquelle in CraftPilot, sofern verfügbar. Ansonsten zeigt HunterPilot die Rezept- oder Vorlageninfo.
- **Einstellungen** schalten die Begleiteranzeige und das Minimap-Symbol ein oder aus. Zum Verschieben zuerst die Begleiteranzeige entriegeln. `/hpilot` öffnet das Fenster auch bei ausgeblendeten Anzeigen.
- **Kleine Karte** zeigt bekannte Händler, Rezeptquellen und Zähmorte. Ein Klick auf den Marker oder auf „Wegpunkt setzen“ wählt das Ziel für den TomTom-Pfeil. Ohne TomTom setzt HunterPilot den Wegpunkt auf der WoW-Weltkarte.

## Installation

`dist/HunterPilot-0.2.6.zip` entpacken und den Ordner `HunterPilot` in den Ordner `_forever_/Interface/AddOns` kopieren. HunterPilot startet bei Jägern. Auctionator, TomTom und CraftPilot sind freiwillig.

## Daten und Grenzen

EP-Zuwächse sind Änderungen zwischen zwei lesbaren Client-Werten. Ein Wert kann mehrere Ereignisse umfassen. Bei Datenlücken lässt HunterPilot den unbekannten Zuwachs aus. Vorhersagen für den nächsten Loyalitätsrang können aus den verfügbaren Clientwerten nicht berechnet werden.

Lehrmöglichkeiten und Munition beziehen sich auf die eingebundene Referenz. Neue Forever-Ränge, seltene Munition, Dropraten und Zugangsvoraussetzungen können davon abweichen. Händlerpreise sind zuletzt beobachtete Angebote. Anzeigen, Einstellungen und Beobachtungen bleiben lokal in den WoW-SavedVariables.

## Entwicklung

`lua5.1 tests/run.lua` startet die Tests mit nachgebildeten WoW-Schnittstellen. `python tools/build.py` erstellt das Addon-ZIP. `python tools/build.py --check` gleicht es mit den Quellen ab. Die [Datenquellen](DATA_SOURCES.md) dokumentieren Lizenz und Revision der Referenz.
