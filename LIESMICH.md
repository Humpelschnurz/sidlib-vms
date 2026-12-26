# SIDLIB

Eine kleine C-Bibliothek für Programme unter VAX/VMS, die im DECnet-Terminal
[SIDTERM](https://github.com/Humpelschnurz/vms-decnet-tools) laufen:
Bildschirm, Tasten, Takt und Ton des SID 6581. Der Ton geht als unsichtbare
Steuerfolge durch die Terminalleitung, der PC spielt ihn ab.

Zwei Beispiele liegen dabei:

- **Jellyfish Alarm** (Quallenalarm), ein Reaktionsspiel mit 20 Bildern je Sekunde:
  Weltraumquallen treiben auf das Riff zu.
- **ORGAN**, das kleinste Beispiel: die Tastatur als Orgel.

[English version](README.md)

## Stand

Fassung 1 ist auf einer VAX mit VMS 5.5-2H4 und DEC C getestet: Der Bau läuft ohne
Meldungen durch, das Spiel hält seine 20 Bilder je Sekunde, der Ton kommt über
SIDTERM an. **Mit VAX C ist es noch nicht getestet**, auf Alpha ebenfalls
nicht; die Bauprozedur sieht beides vor. Fassung 2 übersetzt alle Texte und
Kommentare ins Englische und benennt die Beispiele um, der Programmablauf ist
unverändert.

Ton gibt es ab SIDTERM 0.9. An anderen Terminals ab VT100 läuft alles ohne
Ton. Das Spiel schickt rund 5000 Zeichen je Sekunde, für eine serielle Leitung
mit 9600 Baud ist das zu viel.

## Installieren unter VMS

[`SIDLIB_2.COM`](SIDLIB_2.COM) als Textdatei auf die VAX kopieren. Die Datei
enthält alle Quellen, prüft sich selbst auf Übertragungsfehler und baut dann:

    $ @SIDLIB_2             ! wahlweise mit VAXC oder DECC dahinter
    $ RUN JELLYFISH
    $ RUN ORGAN

Später neu bauen: `@SIDBUILD`

## Anleitung

Alle Aufrufe, ein Grundgerüst für eigene Programme und die Tasten des Spiels
stehen in [liesmich.txt](liesmich.txt). Die Installationsdatei legt sie auch
auf der VAX an, dazu die englische Fassung `SIDLIB.TXT`.

## Aus den Quellen

- `python3 mkinstall.py 3` erzeugt `SIDLIB_3.COM` aus den Quellen.
- `make` baut die Beispiele zum Testen unter Linux.
- `tests/bot.py` spielt das Spiel unter Linux in einem Pseudoterminal,
  `tests/tempo.c` misst die Bilder je Sekunde, auch unter VMS.

## Lizenz

MIT, siehe [LICENSE](LICENSE). Copyright (c) 2026 Humpelschnurz.
