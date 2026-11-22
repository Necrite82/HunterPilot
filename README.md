# HunterPilot

Persönliches Jäger-Addon für WoW Forever (Interface 16001). HunterPilot öffnet sich über das Jäger-Symbol an der Minimap oder über die Begleiteranzeige. Rechtsklick auf die Minimap öffnet die Einstellungen. Die Sprache folgt dem WoW-Client (Deutsch/Englisch).

- **Begleiter** zeigt Stufe, EP, fehlende EP, den zuletzt beobachteten Zuwachs, die EP seit dem Rufen oder Zurücksetzen, Loyalität, Zufriedenheit und freie Trainingspunkte. Die Zufriedenheit hat drei sichtbare Stufen: unglücklich, zufrieden und glücklich. Die Hochrechnung startet erst nach einer Minute. Beim Pet-Wechsel startet eine neue Messung. Die Loyalität zeigt den Rang und, falls der Client den Rang eindeutig liefert, den nächsten Rang.
- **Mein Wunschbegleiter** vergleicht das anvisierte oder von seiner Karte gemerkte Wildtier mit dem aktiven Begleiter. Die Ansicht zeigt die Rolle, bekannte Zähmfähigkeiten und passende Ränge aus der Tierausbildung. Nach dem Zähmen verbindet „Begleiter zuordnen“ den gemerkten Eintrag mit dem aktiven Tier. Die nächste Aktion führt zu Fundort, Aufholguide oder Lernplan.
- **Mini-Anzeige** zeigt Balken für Leben, Fokus oder Mana und EP. Die EP-Prognose verwendet den jüngeren EP-Verlauf und pausiert nach zwei Minuten ohne EP. Linksklick auf den Pfotenknopf füttert mit dem in den Einstellungen gewählten Futter, Rechtsklick wirkt „Tier heilen“. Für den Linksklick muss das Futter in den Taschen liegen, zum aktiven Tier passen und der Kampf beendet sein.
- **Fähigkeiten** trennt Voraussetzungen und Lernquelle je Rang. Wechsle per Schaltfläche zwischen „Nächste Ränge“ und „Alle Ränge“. Öffne einmal „Tierausbildung“, damit HunterPilot erfasst, welche Ränge dein Jäger kennt. Bei Zähmfähigkeiten steht die ungefähre Stufe des niedrigsten bekannten Lehrtiers am Rang. „Lehrtiere anzeigen“ blendet bis zu drei Tiere ein. „Auf Karte zeigen“ öffnet ihren Fundort über der aktuellen Ansicht.
- **Lernplan** vergleicht das Zauberbuch des Begleiters mit den bekannten Rängen seiner Familie bis zu seiner aktuellen Stufe. „Begleiter merken“ speichert diesen Stand für die Zeit im Stall. Der Plan zeigt den nächsten Schritt und summiert die Trainingspunkte ausgewählter Ränge. Ein Lehrtier bündelt passende Ränge unter einem Kartenpunkt. Eine bekannte Alternative in der aktuellen Zone erscheint beim Ersatz eines weiter entfernten Fundorts.
- **Pet-Empfehlungen** vergleicht deinen aktuellen Begleiter mit Familien für Tank, Schaden und PvP. Jede Familie zeigt eine passende Fähigkeit und bekannte Zähmorte. Zähmbare Tiere im aktuellen Gebiet werden bevorzugt. Tipps sind nach Einsatzzweck gewichtet und keine feste Rangliste für jedes Talent-Setup.
- **Wildtier-Tooltips** zeigen die Zähmfähigkeiten bekannter Tiere im Spiel und an Fundorten in HunterPilot. Zum Jägerstatus kommt die Einschätzung für den aktiven Begleiter hinzu, etwa „Upgrade“, „Passt ab Begleiterstufe 48“ oder „Für die Begleiterfamilie ungeeignet“. Öffne „Tierausbildung“, um neu erlernte Jägerränge einzulesen.
- **Aufholguide** zeigt den Stufenabstand zum Jäger, prüft das aktuelle Ziel und vergleicht zwei Durchgänge mit Gebiet, Dauer und gewonnenen Begleiter-EP pro Minute.
- **Fernkampf** liest Waffe, Munition und ausgerüsteten Köcher oder Beutel. Die Ansicht beginnt mit Ausrüstung, passenden Taschenbeständen und Nachkauf. Sie zeigt Händlerpreis, AH-Scan und über CraftPilot bekannte Herstellungsmaterialien zum Vergleich auf 1.000 Schuss. Beträge erscheinen in Gold, Silber und Kupfer. Öffne einen Munitionshändler, um erstmals dessen Angebote einzulesen.
- **Herstellbare Munition** ergänzt den AH-Scanpreis und den Status deiner Ingenieurskunst. Mit geöffnetem Berufsfenster zeigt HunterPilot die mögliche Anzahl an Herstellungen, wenn der Client sie liefert. Erlernte Rezepte lassen sich direkt öffnen. Für unbekannte Rezepte öffnet ein Klick die hinterlegte Lernquelle in CraftPilot, sofern verfügbar. Ansonsten zeigt HunterPilot die Rezept- oder Vorlageninfo.
- **Einstellungen** schalten die Begleiteranzeige und das Minimap-Symbol ein oder aus. Zum Verschieben zuerst die Begleiteranzeige entriegeln. `/hpilot` öffnet das Fenster auch bei ausgeblendeten Anzeigen.
- **Kleine Karte** zeigt bekannte Händler, Rezeptquellen und Zähmorte. Ein Klick auf den Marker oder auf „Wegpunkt setzen“ wählt das Ziel für den TomTom-Pfeil. Ohne TomTom setzt HunterPilot den Wegpunkt auf der WoW-Weltkarte.

## Installation

`dist/HunterPilot-0.3.0.zip` entpacken und den Ordner `HunterPilot` in den Ordner `_forever_/Interface/AddOns` kopieren. HunterPilot startet bei Jägern. Auctionator, TomTom und CraftPilot sind freiwillig.

## Daten und Grenzen

EP-Zuwächse sind Änderungen zwischen zwei lesbaren Client-Werten. Ein Wert kann mehrere Ereignisse umfassen. Bei Datenlücken lässt HunterPilot den unbekannten Zuwachs aus. Vorhersagen für den nächsten Loyalitätsrang können aus den verfügbaren Clientwerten nicht berechnet werden.

Lehrmöglichkeiten und Munition beziehen sich auf die eingebundene Referenz. Neue Forever-Ränge, seltene Munition, Dropraten und Zugangsvoraussetzungen können davon abweichen. Händlerpreise sind zuletzt beobachtete Angebote. Anzeigen, Einstellungen und Beobachtungen bleiben lokal in den WoW-SavedVariables.

## Entwicklung

`lua5.1 tests/run.lua` startet die Tests mit nachgebildeten WoW-Schnittstellen. `python tools/build.py` erstellt das Addon-ZIP. `python tools/build.py --check` gleicht es mit den Quellen ab. Die [Datenquellen](DATA_SOURCES.md) dokumentieren Lizenz und Revision der Referenz.
