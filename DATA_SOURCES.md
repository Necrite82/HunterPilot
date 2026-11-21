# HunterPilot – Datenquellen

- **Spielclient WoW Forever, Interface 16001.** Aktive Begleiterwerte, Zauberbuch, bekannte Tierausbildungsränge, Gegenstände im Inventar, Angebotsstände und Koordinaten liest HunterPilot im Spiel. Die Referenz verwendet die dokumentierten Client-Schnittstellen. HunterPilot bündelt keine Blizzard-Oberflächendateien.
- **Hamingway’s HunterTools, Revision `2b8b21c91da5b984cb12480ab8c0fdf5f26cc0df`.** HunterPilot übernimmt aus den GPL-3.0-or-later-Quellen ausgewählte Fähigkeitsdaten, Rangvoraussetzungen, die dazugehörigen Wildtiere mit einer Position je Karte, deutsche Familiennamen und Referenzangaben zu Munition und Behältern. Das Importskript erzeugt daraus eine reine Datentabelle in `HunterPilot/Data/Reference.lua`. Es übernimmt keine Module oder Oberflächenlogik. [Originalstand auf GitHub](https://github.com/x1ndlmeister-create/HamingwaysHunterTools-Forever/tree/2b8b21c91da5b984cb12480ab8c0fdf5f26cc0df)
- **Originalhinweise.** [ThirdParty/NOTICE.txt](ThirdParty/NOTICE.txt) enthält die Herkunftsangaben des Upstreams und die MIT-Lizenz von Huntmaster mit dem Copyright von Justin Moody. [ThirdParty/SOURCES.json](ThirdParty/SOURCES.json) enthält Dateinamen, Prüfsummen und Umfang des Imports.

HunterPilot steht unter GPL-3.0-or-later. Der Lizenztext liegt in [LICENSE](LICENSE).
