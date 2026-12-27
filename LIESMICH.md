# SIDLIB

Eine kleine C-Bibliothek für Programme unter VAX/VMS, die im DECnet-Terminal
[SIDTERM](https://github.com/Humpelschnurz/vms-decnet-tools) laufen:
Bildschirm, Tasten, Takt und Ton des SID 6581. Der Ton geht als unsichtbare
Steuerfolge durch die Terminalleitung, der PC spielt ihn ab.

Vier Beispiele liegen dabei:

- **Jellyfish Alarm** (Quallenalarm), ein Reaktionsspiel mit 20 Bildern je Sekunde:
  Weltraumquallen treiben auf das Riff zu.
- **Fog Fleet** (Nebelflotte), das alte Spiel mit Papier und Bleistift für
  zwei: Jeder sitzt an einem Terminal derselben VAX und sucht die Flotte des
  anderen im Nebel. Über DECnet geht das auch zwischen zwei Knoten.
- **Sinking Pearls** (Sinkende Perlen), vier in einer Reihe für zwei, mit derselben
  Verbindung.
- **ORGAN**, das kleinste Beispiel: die Tastatur als Orgel.

[English version](README.md)

## Stand

Fassung 5 ist auf einer VAX mit VMS 5.5-2H4 und DEC C ohne Meldungen gebaut.
Zwei Sitzungen haben über SIDTERM Fog Fleet und Sinking Pearls gespielt, nur mit den
Rechten `TMPMBX` und `NETMBX`: auf einem Knoten und über DECnet zwischen dieser
VAX und einer simulierten (SIMH) mit OpenVMS 7.3. Dort liefen die unter 5.5-2H4
gebauten Programme unverändert. Zwei verschiedene Benutzer auf einem Knoten sind
noch nicht erprobt. Die 20 Bilder je Sekunde hielt Jellyfish Alarm in Fassung 1.
**Mit VAX C ist es noch nicht getestet**, auf Alpha ebenfalls nicht; die
Bauprozedur sieht beides vor.

Ton gibt es ab SIDTERM 0.9. An anderen Terminals ab VT100 läuft alles ohne
Ton. Das Spiel schickt rund 5000 Zeichen je Sekunde, für eine serielle Leitung
mit 9600 Baud ist das zu viel.

## Die Spiele ohne Compiler (nur VAX)

Unter [Releases](https://github.com/Humpelschnurz/sidlib-vms/releases) gibt es
die Spiele fertig gebaut für die VAX. Gebaut sind sie unter VMS 5.5-2H4,
gelaufen sind sie auch unter OpenVMS VAX 7.3. Sie brauchen die
Laufzeitbibliothek von DEC C (`DECC$SHR.EXE` und `CMA$TIS_SHR.EXE` in
`SYS$SHARE`). Ältere VMS-Versionen sind nicht erprobt.

Die ZIP-Datei auf dem PC auspacken, `SIDGAMES_VAX.COM` per FTP im ASCII-Modus in
ein leeres Verzeichnis auf der VAX kopieren und dort eingeben:

    $ @SIDGAMES_VAX
    $ RUN JELLYFISH

## Installieren aus den Quellen

[`SIDLIB_5.COM`](SIDLIB_5.COM) als Textdatei auf die VAX kopieren. Die Datei
enthält alle Quellen, prüft sich selbst auf Übertragungsfehler und baut dann:

    $ @SIDLIB_5             ! wahlweise mit VAXC oder DECC dahinter
    $ RUN JELLYFISH
    $ RUN FOGFLEET          ! zu zweit, jeder an einem Terminal
    $ RUN PEARLS            ! ebenso
    $ RUN ORGAN

Später neu bauen: `@SIDBUILD`

## Anleitung

Alle Aufrufe, ein Grundgerüst für eigene Programme und die Tasten der Spiele
stehen in [liesmich.txt](liesmich.txt). Die Installationsdatei legt sie auch
auf der VAX an, dazu die englische Fassung `SIDLIB.TXT`.

## Aus den Quellen

- `python3 mkinstall.py 6` erzeugt `SIDLIB_6.COM` aus den Quellen.
- `python3 mkexe.py VERZEICHNIS` packt die auf der VAX gebauten Programme in die
  Datei für ein Release.
- `make` baut die Beispiele zum Testen unter Linux.
- `tests/duel.py` und `tests/dive.py` lassen zwei Spieler unter Linux gegeneinander
  antreten.
- `tests/bot.py` spielt das Spiel unter Linux in einem Pseudoterminal,
  `tests/tempo.c` misst die Bilder je Sekunde, auch unter VMS.

## Lizenz

MIT, siehe [LICENSE](LICENSE). Copyright (c) 2026 Humpelschnurz.
