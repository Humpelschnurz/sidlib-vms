$! SIDLIB_5.COM - C library for SIDTERM, and three games
$! Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
$!   @SIDLIB_5 [VAXC|DECC]
$ ON WARNING THEN GOTO INST_ABORT
$ L_WANT = 004532
$ C_WANT = 124837
$!
$! First check that this file arrived complete
$ WRITE SYS$OUTPUT "Checking this file ..."
$ L_HAVE = 0
$ C_HAVE = 0
$ SELF = F$ENVIRONMENT("PROCEDURE")
$ OPEN/READ/ERROR=INST_ABORT SID_INST 'SELF'
$INST_READ:
$ READ/END_OF_FILE=INST_COMPLETE SID_INST LINE
$ L_HAVE = L_HAVE + 1
$ C_HAVE = C_HAVE + F$LENGTH(LINE)
$ GOTO INST_READ
$INST_COMPLETE:
$ CLOSE SID_INST
$ IF L_HAVE .EQ. L_WANT .AND. C_HAVE .EQ. C_WANT THEN GOTO INST_CREATE
$ WRITE SYS$OUTPUT "This file was damaged during the transfer."
$ WRITE SYS$OUTPUT "  Lines:      ",L_HAVE," instead of ",L_WANT
$ WRITE SYS$OUTPUT "  Characters: ",C_HAVE," instead of ",C_WANT
$INST_ABORT:
$ SET NOON
$ WRITE SYS$OUTPUT "Installation aborted."
$ EXIT 44
$!
$INST_CREATE:
$ WRITE SYS$OUTPUT "SIDLIB.TXT"
$ CREATE SIDLIB.TXT
$ DECK/DOLLARS="$$END$$"
SIDLIB 5 - screen, keys and SID sound for C programs running in SIDTERM
======================================================================
Deutsche Anleitung: LIESMICH.TXT

INSTALLING
  $ @SIDLIB_5               checks the file, creates the sources, builds
  $ RUN JELLYFISH           the game Jellyfish Alarm
  $ RUN FOGFLEET            the game Fog Fleet for two players
  $ RUN PEARLS              the game Sinking Pearls for two players
  $ RUN ORGAN               a small example, an organ
  To build again: @SIDBUILD, add VAXC or DECC to choose the compiler.

  Sound needs SIDTERM 0.9 or later. On other terminals from VT100 upwards
  everything runs without sound. The game sends about 5000 characters per
  second, too many for a serial line at 9600 baud.

YOUR OWN PROGRAMS
  #include "sidlib.h"
  $ CC/DECC/PREFIX=ALL MYPROG
  $ LINK MYPROG,SIDLIB/LIBRARY
  If the linker misses DECC$ names: append ,SIDDECC.OPT/OPTIONS.
  With VAX C append ,SIDVAXC.OPT/OPTIONS.

BASIC STRUCTURE
  st_open();
  for (;;) {
      c = st_key();                     key or ST_NOKEY
      if (st_break() || c == 'q')
          break;
      st_clear();                       draw the whole picture each time
      st_put(x, y, "Text", ST_RED);
      st_show();                        sends only what has changed
      st_frame(50);                     waits, 20 frames per second
  }
  st_close();

SCREEN (80 x 24, x and y start at 0)
  st_open()        ST_NOTERM no terminal, ST_SILENT no sound,
                   ST_SOUND SIDTERM with sound
  st_close()       restores the terminal; also runs on exit()
  st_clear()       empties the new picture
  st_put(x, y, text, attribute)
                   Combine attributes with |: ST_RED to ST_WHITE,
                   ST_BOLD ST_UNDER ST_BLINK ST_REVERSE ST_GRAPH
                   (VT100 line drawing). Text beyond the edge is cut off.
  st_show()        shows the new picture and sends it at once
  st_redraw()      the next st_show repaints everything

KEYS AND TIME
  st_key()         a character, ST_UP ST_DOWN ST_LEFT ST_RIGHT or ST_NOKEY.
                   Never waits. A terminal does not report when a key is
                   released.
  st_break()       1 once CTRL/C was pressed
  st_ms()          milliseconds since st_open, in steps of 10
  st_frame(ms)     waits for the next frame. Meanwhile the sequences of
                   sid_play continue, so call it regularly.

SOUND (voices 1 to 3)
  sid_volume(0 to 15)               call this first, else it stays silent
  sid_env(voice, a, d, s, r)        envelope, 0 to 15 each
  sid_pulse(voice, 0 to 4095)       pulse width, needed for SID_PULSE
  sid_on(voice, hz, wave)           SID_TRIANGLE SID_SAWTOOTH SID_PULSE
                                    SID_NOISE
  sid_off(voice)
  sid_play(voice, sequence)         plays a sequence in the background
  sid_busy(voice)                   1 while the sequence is playing
  sid_filter(cutoff, resonance, voices, mode)
                                    cutoff 0 to 2047; add up 1, 2, 4 for
                                    the voices; SID_LOWPASS SID_BANDPASS
                                    SID_HIGHPASS
  sid_poke(register, value)         direct access, registers 0 to 24
  sid_quiet()                       silence, all registers to 0
  sid_flush()                       sends at once, otherwise st_show and
                                    st_frame do that

  A sequence, here a falling tone followed by a rest:
     static struct sid_step laser[] = {
         { 110, 1500, 420, SID_SAWTOOTH },    ms, from Hz, to Hz, wave
         {  50,    0,   0, 0 },               Hz = 0 is a rest
         {   0,    0,   0, 0 }                end
     };
     sid_play(1, laser);

  st_open asks the terminal for its type and sends sound only if SIDTERM
  answers. To decide this yourself, before RUN:
     $ DEFINE SIDLIB_SOUND NO       never
     $ DEFINE SIDLIB_SOUND YES      always, without asking

JELLYFISH ALARM
  Jellyfish drift down in chains, rings and curtains. If one reaches the
  reef or something hits your boat, that boat is lost.
  Left/right arrow or A/D       move until another key is pressed
  Down arrow or S               stop
  Space or up arrow             shoot
  X                             sonic blast: pushes all of them back, once
                                per wave
  P pause, R repaint, Q quit
  The message in a bottle at the top gives 100 points and 12 seconds of
  double shots. Every 2500 points earn another boat.

FOG FLEET
  The old pencil and paper game: two fleets search for each other in the
  fog. Two players, each at a terminal of the same VAX. Neither needs a
  special privilege, TMPMBX is enough, and every normal user has that.
  Both start RUN FOGFLEET. One presses O to open a game, the other one
  sees it in the list and joins with its number.
  Placing:  arrows move, T turns, SPACE places, U undoes, A places the
            rest at random. Ships must not touch, not even at corners.
  Battle:   aim with the arrows or type a square such as C7 (0 = row 10),
            SPACE fires. A hit gives another shot, water ends the turn.
  R repaint, Q quit, N another battle at the end. The guest opens the
  first battle, after that the loser of the last one.
  ===  ship    ###  hit    o  water, shot at    .  water    grey  fog
  Around a sunk ship the fog clears by itself.

  If somebody installs FOGFLEET.EXE for all users: read and execute access
  to the file is enough, the game writes no files.

SINKING PEARLS
  Two divers take turns dropping pearls between the kelp. Whoever first gets
  four in a row wins: across, down or diagonal. Starting, joining and
  playing between two nodes work exactly as in Fog Fleet, with RUN PEARLS.
  Left/right arrow or 1-7 choose a lane, SPACE or arrow down drops,
  R repaint, Q quit, N another game at the end. The guest has the white
  pearls and begins, after that the loser of the last game.

FOG FLEET AND SINKING PEARLS BETWEEN TWO NODES (DECnet)
  One player opens a game as usual. The other one, on another node,
  presses N and enters node, user and password for the node of the game.
  The list then shows the games there. No privilege except NETMBX.
  On the node of the game this must be prepared once, in one of two ways:
  1. For one user: copy PAIRNET.COM, made by SIDBUILD, to the login
     directory of the user that the guests will enter.
       $ COPY PAIRNET.COM SYS$LOGIN:
     A proxy account also works, then the user stays empty.
  2. For everybody, by the system manager: a DECnet object. The guests
     then leave the user empty. Use an account without privileges, it
     must be able to read PAIRNET.COM and PAIRNET.EXE.
       NCP> DEFINE OBJECT PAIRNET NUMBER 0 FILE disk:[dir]PAIRNET.COM -
            USER name PASSWORD password
     and the same with SET instead of DEFINE.
  PAIRNET only lists open games and passes messages on. User and password
  cross the network unencrypted, as with every DECnet copy.
  Nodes of one VAXcluster count as different nodes here.

TWO PLAYERS IN YOUR OWN PROGRAMS (pairlib.h, also in SIDLIB.OLB)
  Connects two programs and passes short texts between them.
  pr_init(number)      number of your game, 1 to 50, the same on both sides
  pr_open()            offers a game, 0 = failed
  pr_list(list, max)   finds open games: list[i].where and list[i].who
  pr_node(node, user, password)
                       lists and joins games on another node, "" = here
  pr_join(where)       joins one, 0 = failed
  pr_recv(text)        1 = a message has arrived. Never waits. Call it
                       regularly, it also moves pr_state on
  pr_send(text)        up to 99 characters, 0 = failed
  pr_state()           PR_NONE PR_WAITING PR_JOINING PR_LINKED PR_LOST
  pr_close()           ends the connection
  pr_where()           number of your own game
  pr_error()           why pr_open or pr_join failed
  LOBBY.H has the start screen of both games: lb_start(number, program)
  opens it, lb_run(draw, &opened) returns 1 when the second player is there.

LICENSE
  MIT License

  Copyright (c) 2026 Humpelschnurz

  Permission is hereby granted, free of charge, to any person obtaining a
  copy of this software and associated documentation files (the "Software"),
  to deal in the Software without restriction, including without limitation
  the rights to use, copy, modify, merge, publish, distribute, sublicense,
  and/or sell copies of the Software, and to permit persons to whom the
  Software is furnished to do so, subject to the following conditions:

  The above copyright notice and this permission notice shall be included in
  all copies or substantial portions of the Software.

  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL
  THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
  FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
  DEALINGS IN THE SOFTWARE.
$$END$$
$ WRITE SYS$OUTPUT "LIESMICH.TXT"
$ CREATE LIESMICH.TXT
$ DECK/DOLLARS="$$END$$"
SIDLIB 5 - Bildschirm, Tasten und SID-Ton fuer C-Programme an SIDTERM
====================================================================
English manual: SIDLIB.TXT

INSTALLIEREN
  $ @SIDLIB_5               prueft die Datei, legt die Quellen an, baut
  $ RUN JELLYFISH           das Spiel Jellyfish Alarm (Quallenalarm)
  $ RUN FOGFLEET            das Spiel Fog Fleet (Nebelflotte) zu zweit
  $ RUN PEARLS              Sinking Pearls (Sinkende Perlen) zu zweit
  $ RUN ORGAN               kleines Beispiel, eine Orgel
  Neu bauen: @SIDBUILD, wahlweise mit VAXC oder DECC dahinter.

  Den Ton gibt es nur ueber SIDTERM ab 0.9. An anderen Terminals ab VT100
  laeuft alles ohne Ton. Das Spiel schickt rund 5000 Zeichen je Sekunde,
  fuer eine serielle Leitung mit 9600 Baud ist das zu viel.

EIGENE PROGRAMME
  #include "sidlib.h"
  $ CC/DECC/PREFIX=ALL MEINS
  $ LINK MEINS,SIDLIB/LIBRARY
  Falls der Linker DECC$-Namen vermisst: ,SIDDECC.OPT/OPTIONS anhaengen.
  Mit VAX C gehoert ,SIDVAXC.OPT/OPTIONS dahinter.

GRUNDGERUEST
  st_open();
  for (;;) {
      c = st_key();                     Taste oder ST_NOKEY
      if (st_break() || c == 'q')
          break;
      st_clear();                       Bild jedes Mal ganz aufbauen
      st_put(x, y, "Text", ST_RED);
      st_show();                        schickt nur, was sich aenderte
      st_frame(50);                     wartet, 20 Bilder je Sekunde
  }
  st_close();

BILDSCHIRM (80 x 24, x und y ab 0)
  st_open()        ST_NOTERM kein Terminal, ST_SILENT ohne Ton,
                   ST_SOUND SIDTERM mit Ton
  st_close()       stellt das Terminal zurueck; laeuft auch bei exit()
  st_clear()       leert das neue Bild
  st_put(x, y, text, attribut)
                   Attribute mit | verbinden: ST_RED bis ST_WHITE,
                   ST_BOLD ST_UNDER ST_BLINK ST_REVERSE ST_GRAPH
                   (Grafikzeichen des VT100). Was ueber den Rand geht,
                   wird abgeschnitten.
  st_show()        zeigt das neue Bild und schickt es sofort ab
  st_redraw()      das naechste st_show malt alles neu

TASTEN UND ZEIT
  st_key()         Zeichen, ST_UP ST_DOWN ST_LEFT ST_RIGHT oder ST_NOKEY.
                   Wartet nie. Ein Terminal meldet nicht, wann eine Taste
                   losgelassen wird.
  st_break()       1, sobald CTRL/C gedrueckt wurde
  st_ms()          Millisekunden seit st_open, in Schritten von 10
  st_frame(ms)     wartet auf den naechsten Takt. Waehrenddessen laufen
                   die Tonfolgen von sid_play weiter, also regelmaessig
                   aufrufen.

TON (Stimme 1 bis 3)
  sid_volume(0 bis 15)              zuerst aufrufen, sonst bleibt es still
  sid_env(stimme, a, d, s, r)       Huellkurve, je 0 bis 15
  sid_pulse(stimme, 0 bis 4095)     Pulsbreite, noetig fuer SID_PULSE
  sid_on(stimme, hz, welle)         SID_TRIANGLE SID_SAWTOOTH SID_PULSE
                                    SID_NOISE
  sid_off(stimme)
  sid_play(stimme, folge)           spielt eine Folge nebenher ab
  sid_busy(stimme)                  1, solange die Folge laeuft
  sid_filter(grenze, resonanz, stimmen, art)
                                    grenze 0 bis 2047; stimmen 1, 2, 4
                                    addieren; SID_LOWPASS SID_BANDPASS
                                    SID_HIGHPASS
  sid_poke(register, wert)          direkt, Register 0 bis 24
  sid_quiet()                       Stille, alle Register auf 0
  sid_flush()                       sofort abschicken, sonst machen das
                                    st_show und st_frame

  Eine Tonfolge, hier ein fallender Ton und danach eine Pause:
     static struct sid_step laser[] = {
         { 110, 1500, 420, SID_SAWTOOTH },    ms, von Hz, nach Hz, Welle
         {  50,    0,   0, 0 },               Hz = 0 ist eine Pause
         {   0,    0,   0, 0 }                Ende
     };
     sid_play(1, laser);

  st_open fragt das Terminal nach seinem Typ und schickt Ton nur, wenn
  SIDTERM antwortet. Das laesst sich vor RUN festlegen:
     $ DEFINE SIDLIB_SOUND NO       nie
     $ DEFINE SIDLIB_SOUND YES      immer, ohne zu fragen

JELLYFISH ALARM (QUALLENALARM)
  Quallen treiben in Ketten, Ringen und Vorhaengen herab. Faellt eine auf
  das Riff oder trifft etwas das Boot, ist ein Boot verloren.
  Pfeil links/rechts oder A/D   fahren, bis eine andere Taste kommt
  Pfeil runter oder S           anhalten
  Leertaste oder Pfeil hoch     schiessen
  X                             Schallstoss: draengt alle zurueck, einmal
                                je Welle
  P Pause, R Bild neu malen, Q Ende
  Die Flaschenpost oben bringt 100 Punkte und 12 Sekunden Doppelschuss.
  Alle 2500 Punkte gibt es ein Boot dazu.

FOG FLEET (NEBELFLOTTE)
  Das alte Spiel mit Papier und Bleistift: Zwei Flotten suchen einander im
  Nebel. Zwei Spieler, jeder an einem Terminal derselben VAX. Besondere
  Rechte braucht keiner, TMPMBX genuegt, und das hat jeder Benutzer.
  Beide starten RUN FOGFLEET. Einer eroeffnet mit O, der andere sieht das
  Spiel in der Liste und steigt mit der Ziffer davor ein.
  Aufstellen: Pfeile bewegen, T dreht, Leertaste setzt, U nimmt zurueck,
              A setzt den Rest zufaellig. Schiffe duerfen sich nicht
              beruehren, auch nicht ueber Eck.
  Gefecht:    mit den Pfeilen zielen oder ein Feld wie C7 tippen (0 ist
              Zeile 10), Leertaste schiesst. Nach einem Treffer darf man
              noch einmal, bei Wasser ist der andere dran.
  R Bild neu malen, Q Ende, N am Schluss ein neues Gefecht. Das erste
  beginnt der Gast, jedes weitere der Verlierer des letzten.
  ===  Schiff   ###  Treffer   o  beschossen, Wasser   .  Wasser
  grau Nebel. Um ein versenktes Schiff lichtet er sich von selbst.

  Soll FOGFLEET.EXE fuer alle Benutzer bereitliegen, genuegt das Recht zum
  Lesen und Ausfuehren; das Spiel legt keine Dateien an.

SINKING PEARLS (SINKENDE PERLEN)
  Zwei Taucher lassen abwechselnd Perlen zwischen den Tang sinken. Wer
  zuerst vier in einer Reihe hat, gewinnt: waagerecht, senkrecht oder
  schraeg. Eroeffnen, Einsteigen und das Spiel zwischen zwei Knoten gehen
  genau wie bei Fog Fleet, nur mit RUN PEARLS.
  Pfeil links/rechts oder 1-7 waehlt die Bahn, Leertaste oder Pfeil runter
  laesst fallen, R malt neu, Q Ende, N am Schluss ein neues Spiel. Der Gast
  hat die weissen Perlen und beginnt, danach der Verlierer des letzten.

FOG FLEET UND SINKING PEARLS ZWISCHEN ZWEI KNOTEN (DECnet)
  Einer eroeffnet wie gewohnt. Der andere drueckt auf seinem Knoten N und
  gibt Knoten, Benutzer und Passwort fuer den Knoten des Spiels ein. Die
  Liste zeigt dann die Spiele dort. An Rechten genuegt NETMBX.
  Auf dem Knoten des Spiels ist einmal etwas vorzubereiten, entweder:
  1. Fuer einen Benutzer: PAIRNET.COM, von SIDBUILD angelegt, in das
     Login-Verzeichnis des Benutzers kopieren, den die Gaeste eingeben.
       $ COPY PAIRNET.COM SYS$LOGIN:
     Mit einem Proxy-Konto bleibt der Benutzer leer.
  2. Fuer alle, durch den Systemverwalter: ein DECnet-Objekt. Die Gaeste
     lassen den Benutzer dann leer. Ein Konto ohne Sonderrechte nehmen,
     es muss PAIRNET.COM und PAIRNET.EXE lesen duerfen.
       NCP> DEFINE OBJECT PAIRNET NUMBER 0 FILE platte:[verz]PAIRNET.COM -
            USER name PASSWORD passwort
     und dasselbe mit SET statt DEFINE.
  PAIRNET zeigt nur offene Spiele und reicht Nachrichten weiter. Benutzer
  und Passwort gehen wie bei jeder DECnet-Kopie unverschluesselt durchs
  Netz. Knoten eines VAXclusters gelten hier als verschiedene Knoten.

ZWEI SPIELER IN EIGENEN PROGRAMMEN (pairlib.h, auch in SIDLIB.OLB)
  Verbindet zwei Programme und reicht kurze Texte zwischen ihnen durch.
  pr_init(nummer)      Nummer des Spiels, 1 bis 50, auf beiden Seiten gleich
  pr_open()            eroeffnet ein Spiel, 0 = misslungen
  pr_list(liste, max)  sucht offene Spiele: liste[i].where, liste[i].who
  pr_node(knoten, benutzer, passwort)
                       sucht auf einem anderen Knoten, "" = hier
  pr_join(where)       steigt ein, 0 = misslungen
  pr_recv(text)        1 = Nachricht da. Wartet nie. Regelmaessig aufrufen,
                       das bringt auch pr_state voran
  pr_send(text)        hoechstens 99 Zeichen, 0 = misslungen
  pr_state()           PR_NONE PR_WAITING PR_JOINING PR_LINKED PR_LOST
  pr_close()           beendet die Verbindung
  pr_where()           Nummer des eigenen Spiels
  pr_error()           warum pr_open oder pr_join misslang
  LOBBY.H enthaelt das Startmenue beider Spiele: lb_start(nummer, programm)
  oeffnet es, lb_run(malen, &opened) liefert 1, sobald der zweite da ist.

LIZENZ
  MIT License, Copyright (c) 2026 Humpelschnurz.
  Der Wortlaut steht in SIDLIB.TXT.
$$END$$
$ WRITE SYS$OUTPUT "SIDLIB.H"
$ CREATE SIDLIB.H
$ DECK/DOLLARS="$$END$$"
/*
 * SIDLIB.H - screen, keys and SID sound for C programs running in SIDTERM
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#ifndef SIDLIB_H
#define SIDLIB_H

/* ---- Screen: 80 x 24, x = 0 to 79, y = 0 to 23 ---- */

#define ST_COLS 80
#define ST_ROWS 24

/* Colors (color terminals only) and attributes, combine them with | */
#define ST_NORMAL   0
#define ST_RED      1
#define ST_GREEN    2
#define ST_YELLOW   3
#define ST_BLUE     4
#define ST_MAGENTA  5
#define ST_CYAN     6
#define ST_WHITE    7
#define ST_BOLD     8
#define ST_UNDER    16
#define ST_BLINK    32
#define ST_REVERSE  64
#define ST_GRAPH    128         /* VT100 line drawing, "q" = line */

/* Result of st_open */
#define ST_NOTERM   0           /* no terminal, nothing will be shown */
#define ST_SILENT   1           /* terminal without sound */
#define ST_SOUND    2           /* SIDTERM, sound is on */

int  st_open(void);
void st_close(void);            /* happens by itself at program exit */
int  st_break(void);            /* 1 = CTRL/C was pressed */

void st_clear(void);
void st_put(int x, int y, char *text, int attr);
void st_show(void);             /* only this shows the changes */
void st_redraw(void);           /* the next st_show repaints everything */

/* ---- Keys ---- */

#define ST_NOKEY    (-1)
#define ST_UP       256
#define ST_DOWN     257
#define ST_RIGHT    258
#define ST_LEFT     259

int  st_key(void);              /* never waits */

/* ---- Time ---- */

long st_ms(void);               /* since st_open, in steps of 10 */
void st_frame(int ms);          /* waits for the next frame */

/* ---- SID: voices 1 to 3 ---- */

#define SID_TRIANGLE 16
#define SID_SAWTOOTH 32
#define SID_PULSE    64
#define SID_NOISE    128

#define SID_LOWPASS  16
#define SID_BANDPASS 32
#define SID_HIGHPASS 64

/* One step of a sequence: glide from hz to hz2 for ms milliseconds.
   hz2 = 0 holds the note, hz = 0 is a rest, ms = 0 ends the sequence. */
struct sid_step {
    int ms;
    int hz;
    int hz2;
    int wave;
};

void sid_poke(int reg, int value);      /* registers 0 to 24 */
void sid_volume(int volume);            /* 0 to 15 */
void sid_env(int voice, int attack, int decay, int sustain, int release);
void sid_pulse(int voice, int width);   /* 0 to 4095, 2048 = square */
void sid_filter(int cutoff, int resonance, int voices, int mode);
void sid_on(int voice, int hz, int wave);
void sid_off(int voice);
void sid_play(int voice, struct sid_step *steps);  /* in the background */
int  sid_busy(int voice);
void sid_quiet(void);                   /* all off, registers to 0 */
void sid_flush(void);                   /* send at once */

#endif
$$END$$
$ WRITE SYS$OUTPUT "SIDLIB.C"
$ CREATE SIDLIB.C
$ DECK/DOLLARS="$$END$$"
/*
 * SIDLIB.C - screen, keys and SID sound for C programs running in SIDTERM
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 *
 * The sound travels in the terminal data as an invisible control sequence:
 *   ESC _ S @TTTT RRVV RRVV ... ESC \     (without the blanks)
 *   ESC _ S R ESC \                       silence
 * TTTT = milliseconds, RR = SID register, VV = value, all hexadecimal.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <signal.h>
#include "sidlib.h"

/* Detect VMS: VAX C or DEC C (VAX, AXP) */
#ifdef VMS
#define ON_VMS 1
#else
#ifdef VAXC
#define ON_VMS 1
#else
#ifdef __VMS
#define ON_VMS 1
#endif
#endif
#endif

#ifdef ON_VMS
#include <unixio.h>
#include <iodef.h>
#include <descrip.h>
extern int sys$gettim();
extern int sys$assign();
extern int sys$qiow();
extern int lib$wait();
#else
#include <sys/types.h>
#include <sys/time.h>
#include <termios.h>
extern long read(int fd, void *buf, unsigned long n);
extern long write(int fd, const void *buf, unsigned long n);
extern int isatty(int fd);
#endif

#define OBUF 512                /* one QIO carries this much at most */
#define TONE_MAX 200            /* length of a sound sequence */
#define SLICE 20                /* ms between the steps of a glide */
#define ASK_SECS 2              /* wait this long for the answer */
#define ESC_MS 150              /* after that it was just the ESC key */

static int mode = ST_NOTERM;
static int is_open = 0;
static volatile int broken = 0;

/* ---- Terminal ---- */

#ifdef ON_VMS
static unsigned short chan = 0;

static int term_open(void)
{
    static struct dsc$descriptor_s dev;
    static char name[] = "SYS$OUTPUT";

    if (isatty(0) != 1 || isatty(1) != 1)
        return 0;
    dev.dsc$w_length = sizeof(name) - 1;
    dev.dsc$b_dtype = DSC$K_DTYPE_T;
    dev.dsc$b_class = DSC$K_CLASS_S;
    dev.dsc$a_pointer = name;
    return chan != 0 || (sys$assign(&dev, &chan, 0, 0) & 1);
}

static void term_restore(void)
{
}

/* NOFORMAT: the driver must neither count columns nor wrap lines */
static void term_write(char *buf, int len)
{
    unsigned short iosb[4];

    (void)sys$qiow(0, chan, IO$_WRITEVBLK | IO$M_NOFORMAT, iosb, 0, 0,
                   buf, len, 0, 0, 0, 0);
}

/* Over DECnet, VMS collects output until a packet is full. Asking for
   the type-ahead count makes it send the output at once. */
static void term_push(void)
{
    unsigned short iosb[4];
    unsigned int count[2];

    (void)sys$qiow(0, chan, IO$_SENSEMODE | IO$M_TYPEAHDCNT, iosb, 0, 0,
                   count, 8, 0, 0, 0, 0);
}

/* One character, -1 = none arrived within secs seconds */
static int term_read(int secs)
{
    unsigned short iosb[4];
    unsigned int noterm[2];
    char ch;
    int status;

    noterm[0] = 0;              /* no character terminates the read */
    noterm[1] = 0;
    ch = 0;
    iosb[1] = 0;
    status = sys$qiow(0, chan,
                      IO$_READLBLK | IO$M_TIMED | IO$M_NOECHO | IO$M_NOFILTR,
                      iosb, 0, 0, &ch, 1, secs, noterm, 0, 0);
    if (!(status & 1) || iosb[1] == 0)
        return -1;
    return ch & 0xFF;
}

static void nap(int ms)
{
    float sec;

    sec = (float)(ms / 1000.0);
    (void)lib$wait(&sec);
}

long st_ms(void)
{
    static int first = 1;
    static unsigned int start[2];
    unsigned int now[2];        /* 64 bits in steps of 100 ns */

    (void)sys$gettim(now);
    if (first) {
        first = 0;
        start[0] = now[0];
        start[1] = now[1];
    }
    return (long)((((double)now[1] - (double)start[1]) * 4294967296.0 +
                   ((double)now[0] - (double)start[0])) / 100000.0) * 10;
}
#else
static struct termios saved;

static int term_open(void)
{
    struct termios raw;

    if (isatty(0) != 1 || isatty(1) != 1 || tcgetattr(0, &saved) != 0)
        return 0;
    raw = saved;
    raw.c_lflag &= ~(ICANON | ECHO);
    raw.c_iflag &= ~ICRNL;
    raw.c_cc[VMIN] = 0;
    raw.c_cc[VTIME] = 0;
    tcsetattr(0, TCSANOW, &raw);
    return 1;
}

static void term_restore(void)
{
    tcsetattr(0, TCSANOW, &saved);
}

static void term_write(char *buf, int len)
{
    long n;

    while (len > 0 && (n = write(1, buf, len)) > 0) {
        buf += n;
        len -= (int)n;
    }
}

static void term_push(void)
{
}

static int term_read(int secs)
{
    fd_set set;
    struct timeval tv;
    char ch;

    FD_ZERO(&set);
    FD_SET(0, &set);
    tv.tv_sec = secs;
    tv.tv_usec = 0;
    if (select(1, &set, NULL, NULL, &tv) <= 0 || read(0, &ch, 1) != 1)
        return -1;
    return ch & 0xFF;
}

static void nap(int ms)
{
    struct timeval tv;

    tv.tv_sec = 0;
    tv.tv_usec = ms * 1000L;
    (void)select(0, NULL, NULL, NULL, &tv);
}

long st_ms(void)
{
    static int first = 1;
    static struct timeval start;
    struct timeval now;

    gettimeofday(&now, NULL);
    if (first) {
        first = 0;
        start = now;
    }
    return ((now.tv_sec - start.tv_sec) * 1000L +
            (now.tv_usec - start.tv_usec) / 1000) / 10 * 10;
}
#endif

/* Collect the output, every QIO takes time */
static char obuf[OBUF];
static int olen = 0;

static void out_flush(void)
{
    if (olen > 0)
        term_write(obuf, olen);
    olen = 0;
}

static void out_char(int c)
{
    if (olen >= OBUF)
        out_flush();
    obuf[olen++] = (char)c;
}

static void out_str(char *s)
{
    while (*s)
        out_char(*s++);
}

/* ---- Opening and closing ---- */

static void on_break(int sig)
{
    (void)sig;
    signal(SIGINT, on_break);   /* VMS resets the handler */
    broken = 1;
}

int st_break(void)
{
    return broken;
}

/* SIDTERM answers ESC [ c with ESC [ ? 62;1;6 c */
static int ask_sidterm(void)
{
    static char answer[] = "\033[?62;1;6c";
    long end;
    int c, n;

    out_str("\033[c");
    out_flush();
    end = st_ms() + ASK_SECS * 1000L;
    n = 0;
    while (!broken && st_ms() <= end) {
        c = term_read(ASK_SECS);
        if (c < 0)
            return 0;
        if (c == 27)
            n = 1;
        else if (n > 0 && c == answer[n])
            n++;
        else if (n > 2 && c == 'c')
            return 0;           /* some other terminal */
        else if (n <= 2 || !((c >= '0' && c <= '9') || c == ';'))
            n = 0;              /* a key, not an answer */
        else
            n = 3;              /* other identification, read up to c */
        if (n > 0 && answer[n] == 0)
            return 1;
    }
    return 0;
}

static int want_sound(void)
{
    char *s;

    s = getenv("SIDLIB_SOUND");
    /* NO or NEIN, YES or JA */
    if (s != NULL && (*s == 'N' || *s == 'n'))
        return 0;
    if (s != NULL && (*s == 'J' || *s == 'j' || *s == 'Y' || *s == 'y'))
        return 1;
    return ask_sidterm();
}

int st_open(void)
{
    static int hooked = 0;

    if (is_open)
        return mode;
    (void)st_ms();
    if (!term_open())
        return ST_NOTERM;
    is_open = 1;
    broken = 0;
    mode = ST_SILENT;
    signal(SIGINT, on_break);
    if (!hooked)
        (void)atexit(st_close);
    hooked = 1;
    if (want_sound())
        mode = ST_SOUND;
    out_str("\033[?25l\033[?7l");       /* cursor off, no wrapping */
    st_clear();
    st_redraw();
    sid_quiet();
    return mode;
}

void st_close(void)
{
    if (!is_open)
        return;
    sid_quiet();
    out_str("\033(B\033[0m\033[?7h\033[?25h\033[24;1H\r\n");
    out_flush();
    term_push();
    term_restore();
    is_open = 0;
    mode = ST_NOTERM;
}

/* ---- Screen: want is the new picture, have the one being shown ---- */

static unsigned char want_c[ST_ROWS][ST_COLS], want_a[ST_ROWS][ST_COLS];
static unsigned char have_c[ST_ROWS][ST_COLS], have_a[ST_ROWS][ST_COLS];
static int redraw = 1;
static int cur_a = 0;           /* attribute currently set */

void st_clear(void)
{
    memset((char *)want_c, ' ', sizeof(want_c));
    memset((char *)want_a, 0, sizeof(want_a));
}

void st_put(int x, int y, char *text, int attr)
{
    int c;

    if (y < 0 || y >= ST_ROWS)
        return;
    for (; *text && x < ST_COLS; text++, x++) {
        c = *text & 0xFF;
        if (x < 0 || c < 32 || (c > 126 && c < 160))
            continue;
        want_c[y][x] = (unsigned char)c;
        want_a[y][x] = (unsigned char)attr;
    }
}

void st_redraw(void)
{
    redraw = 1;
}

static void set_attr(int a)
{
    char buf[8];

    if (a == cur_a)
        return;
    if ((a ^ cur_a) & ST_GRAPH)
        out_str(a & ST_GRAPH ? "\033(0" : "\033(B");
    if ((a ^ cur_a) & 127) {
        out_str("\033[0");
        if (a & ST_BOLD)
            out_str(";1");
        if (a & ST_UNDER)
            out_str(";4");
        if (a & ST_BLINK)
            out_str(";5");
        if (a & ST_REVERSE)
            out_str(";7");
        if (a & 7) {
            sprintf(buf, ";3%d", a & 7);
            out_str(buf);
        }
        out_char('m');
    }
    cur_a = a;
}

#define SAME(y, x) (want_c[y][x] == have_c[y][x] && \
                    want_a[y][x] == have_a[y][x])

void st_show(void)
{
    char buf[16];
    int x, y, i, cx, cy;

    if (!is_open)
        return;
    sid_flush();                /* the sound belongs to the new picture */
    if (redraw) {
        redraw = 0;
        out_str("\033(B\033[0m\033[2J");
        cur_a = 0;
        memset((char *)have_c, ' ', sizeof(have_c));
        memset((char *)have_a, 0, sizeof(have_a));
    }
    cx = cy = -1;               /* cursor position unknown */
    for (y = 0; y < ST_ROWS; y++)
        for (x = 0; x < ST_COLS; x++) {
            if (SAME(y, x))
                continue;
            /* write small gaps as well, that is shorter */
            if (cy == y && x - cx <= 4) {
                for (i = cx; i < x && want_a[y][i] == cur_a; i++)
                    ;
                if (i == x)
                    for (; cx < x; cx++)
                        out_char(want_c[y][cx]);
            }
            if (cy != y || cx != x) {
                sprintf(buf, "\033[%d;%dH", y + 1, x + 1);
                out_str(buf);
            }
            set_attr(want_a[y][x]);
            out_char(want_c[y][x]);
            have_c[y][x] = want_c[y][x];
            have_a[y][x] = want_a[y][x];
            cy = y;
            cx = x + 1;
        }
    if (cy >= 0) {
        out_flush();
        term_push();
    }
}

/* ---- Keys ---- */

/* Arrow keys send ESC [ A or ESC O A, possibly split over several packets.
   Other sequences, such as function keys, are skipped. */
int st_key(void)
{
    static int state = 0;       /* 1 after ESC, 2 in the sequence */
    static long since = 0;
    int c;

    if (!is_open)
        return ST_NOKEY;
    for (;;) {
        c = term_read(0);
        if (c < 0) {
            if (state == 0 || st_ms() - since < ESC_MS)
                return ST_NOKEY;
            c = state;
            state = 0;
            return c == 1 ? 27 : ST_NOKEY;
        }
        if (c == 27 || c == 0x9B || c == 0x8F) {
            state = c == 27 ? 1 : 2;
            since = st_ms();
        } else if (state == 1) {
            state = c == '[' || c == 'O' ? 2 : 0;
            if (state == 0)
                return c;
        } else if (state == 2) {
            if (c < '@')
                continue;       /* digits and ; */
            state = 0;
            if (c >= 'A' && c <= 'D')
                return ST_UP + c - 'A';
        } else {
            return c;
        }
    }
}

/* ---- SID ---- */

static char tone[TONE_MAX + 16];
static int tone_len = 0;        /* 0 = no sequence started */
static long tone_ms = 0;        /* time of the sequence started */
static int reg[25];             /* what the terminal got last */

static struct {
    struct sid_step *step;      /* NULL = nothing is playing */
    long start;
} play[3];

void sid_flush(void)
{
    if (tone_len == 0)
        return;
    out_flush();                /* keep the order */
    strcpy(tone + tone_len, "\033\\");
    term_write(tone, tone_len + 2);
    tone_len = 0;
    term_push();
}

void sid_poke(int r, int value)
{
    long now;

    if (mode != ST_SOUND || r < 0 || r > 24)
        return;
    value &= 255;
    /* Repeated values matter only for the control registers */
    if (reg[r] == value && r != 4 && r != 11 && r != 18)
        return;
    reg[r] = value;
    now = st_ms();
    if (tone_len > 0 && (now != tone_ms || tone_len + 4 > TONE_MAX))
        sid_flush();
    if (tone_len == 0) {
        tone_ms = now;
        sprintf(tone, "\033_S@%04lX", now & 0xFFFFL);
        tone_len = strlen(tone);
    }
    sprintf(tone + tone_len, "%02X%02X", r, value);
    tone_len += 4;
}

/* First register of a voice, -1 = no such voice */
static int voice_base(int voice)
{
    return voice >= 1 && voice <= 3 ? (voice - 1) * 7 : -1;
}

static void set_hz(int b, long hz)
{
    long f;

    f = hz * 16777L / 1000;     /* Hz * 2^24 / 1 MHz */
    if (f > 65535L)
        f = 65535L;
    if (f < 0)
        f = 0;
    sid_poke(b, (int)(f & 255));
    sid_poke(b + 1, (int)(f >> 8));
}

void sid_volume(int volume)
{
    sid_poke(24, (reg[24] & 0xF0) | (volume & 15));
}

void sid_env(int voice, int attack, int decay, int sustain, int release)
{
    int b;

    b = voice_base(voice);
    if (b < 0)
        return;
    sid_poke(b + 5, (attack & 15) * 16 + (decay & 15));
    sid_poke(b + 6, (sustain & 15) * 16 + (release & 15));
}

void sid_pulse(int voice, int width)
{
    int b;

    b = voice_base(voice);
    if (b < 0)
        return;
    sid_poke(b + 2, width & 255);
    sid_poke(b + 3, width >> 8 & 15);
}

/* cutoff 0 to 2047, voices: 1, 2 and 4 for voice 1, 2 and 3 */
void sid_filter(int cutoff, int resonance, int voices, int fmode)
{
    sid_poke(21, cutoff & 7);
    sid_poke(22, cutoff >> 3 & 255);
    sid_poke(23, (resonance & 15) * 16 + (voices & 7));
    sid_poke(24, (reg[24] & 15) | (fmode & 0x70));
}

static void gate_on(int b, int hz, int wave)
{
    set_hz(b, (long)hz);
    if (reg[b + 4] & 1)
        sid_poke(b + 4, reg[b + 4] & 254);      /* strike again */
    sid_poke(b + 4, (wave & 0xF0) | 1);
}

static void gate_off(int b)
{
    if (reg[b + 4] & 1)
        sid_poke(b + 4, reg[b + 4] & 254);
}

void sid_on(int voice, int hz, int wave)
{
    int b;

    b = voice_base(voice);
    if (b < 0)
        return;
    play[voice - 1].step = NULL;
    gate_on(b, hz, wave);
}

void sid_off(int voice)
{
    int b;

    b = voice_base(voice);
    if (b < 0)
        return;
    play[voice - 1].step = NULL;
    gate_off(b);
}

static void step_begin(int v)
{
    struct sid_step *s;

    s = play[v].step;
    if (s->ms <= 0) {
        play[v].step = NULL;
        gate_off(v * 7);
    } else if (s->hz <= 0) {
        gate_off(v * 7);
    } else {
        gate_on(v * 7, s->hz, s->wave);
    }
}

void sid_play(int voice, struct sid_step *steps)
{
    if (voice_base(voice) < 0 || steps == NULL || mode != ST_SOUND)
        return;
    play[voice - 1].step = steps;
    play[voice - 1].start = st_ms();
    step_begin(voice - 1);
}

int sid_busy(int voice)
{
    return voice_base(voice) >= 0 && play[voice - 1].step != NULL;
}

/* Continue the sequences being played */
static void sid_update(void)
{
    struct sid_step *s;
    long now, t;
    int v;

    now = st_ms();
    for (v = 0; v < 3; v++) {
        while (play[v].step != NULL &&
               now - play[v].start >= play[v].step->ms) {
            play[v].start += play[v].step->ms;
            play[v].step++;
            step_begin(v);
        }
        s = play[v].step;
        if (s != NULL && s->hz > 0 && s->hz2 > 0 && s->hz2 != s->hz) {
            t = now - play[v].start;
            set_hz(v * 7, s->hz + (long)(s->hz2 - s->hz) * t / s->ms);
        }
    }
    sid_flush();
}

void sid_quiet(void)
{
    int i;

    for (i = 0; i < 3; i++)
        play[i].step = NULL;
    for (i = 0; i < 25; i++)
        reg[i] = 0;
    if (mode != ST_SOUND)
        return;
    sid_flush();
    out_str("\033_SR\033\\");
    out_flush();
    term_push();
}

/* ---- Timing ---- */

void st_frame(int ms)
{
    static long next = 0;
    long now, rest;

    now = st_ms();
    next += ms;
    if (next < now || next > now + ms)
        next = now + (next < now ? 0 : ms);     /* late: don't catch up */
    for (;;) {
        sid_update();
        rest = next - st_ms();
        if (rest <= 0 || broken)
            break;
        nap(rest > SLICE ? SLICE : (int)rest);
    }
}
$$END$$
$ WRITE SYS$OUTPUT "PAIRLIB.H"
$ CREATE PAIRLIB.H
$ DECK/DOLLARS="$$END$$"
/*
 * PAIRLIB.H - connects two programs, for games with two players
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#ifndef PAIRLIB_H
#define PAIRLIB_H

/* Pass this to pr_init, a different number for every game: 1 to 50 */
#define PR_FOGFLEET 1
#define PR_PEARLS   2

#define PR_TEXT 100             /* longest message, including the 0 */

/* Result of pr_state */
#define PR_NONE     0           /* no connection */
#define PR_WAITING  1           /* pr_open: nobody has joined yet */
#define PR_JOINING  2           /* pr_join: no answer yet */
#define PR_LINKED   3           /* connected */
#define PR_LOST     4           /* the other side is gone or refused */

struct pr_game {
    char where[32];             /* for pr_join */
    char who[32];               /* user who opened it */
};

void  pr_init(int game);
int   pr_node(char *node, char *user, char *password);  /* 0 = failed */
int   pr_list(struct pr_game *list, int max);   /* open games */
int   pr_open(void);            /* offer a game, 0 = failed */
int   pr_join(char *where);     /* join a game, 0 = failed */
int   pr_state(void);
int   pr_send(char *text);      /* 0 = failed */
int   pr_recv(char *text);      /* 0 = no message. Never waits */
void  pr_close(void);
char *pr_where(void);           /* number of the own game */
char *pr_error(void);           /* why pr_open or pr_join failed */

#endif
$$END$$
$ WRITE SYS$OUTPUT "PAIRLIB.C"
$ CREATE PAIRLIB.C
$ DECK/DOLLARS="$$END$$"
/*
 * PAIRLIB.C - connects two programs, for games with two players
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 *
 * On VMS each player owns a temporary mailbox and writes into the one of
 * the other player. This needs no privilege except TMPMBX. Games are found
 * by the message size of their mailbox, which is different for every game.
 * On Unix, for tests, sockets take the place of the mailboxes.
 *
 * The first character of each message is its kind:
 *   H hello, followed by the mailbox of the sender    Y accepted
 *   N refused, already playing                        B bye
 *   D data, followed by the text
 *
 * A game on another node is reached through the program PAIRNET there,
 * which passes the messages on. PAIRNET.C lists its messages.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "pairlib.h"
#include "netlink.h"

/* Detect VMS: VAX C or DEC C (VAX, AXP) */
#ifdef VMS
#define ON_VMS 1
#else
#ifdef VAXC
#define ON_VMS 1
#else
#ifdef __VMS
#define ON_VMS 1
#endif
#endif
#endif

#define RAW 256                 /* room for one message */
#define JOIN_SECS 6             /* wait this long for the answer */

static int state = PR_NONE;
static int game_id = 0;
static char own[32] = "";       /* own mailbox */
static char error[80] = "";
static unsigned int peer = 0;   /* process on the other side */
static time_t since = 0;        /* start of joining, last check */
static int remote = 0;          /* 1 = pr_node has connected us */
static struct pr_game far[9];   /* open games there */
static struct pr_game found[9]; /* the same, still arriving */
static int fars = 0, founds = 0;

#ifdef ON_VMS
#include <iodef.h>
#include <descrip.h>
#include <dvidef.h>
extern int sys$assign();
extern int sys$crembx();
extern int sys$dassgn();
extern int sys$device_scan();
extern int sys$getdviw();
extern int sys$idtoasc();
extern int sys$qiow();
extern int sys$setrwm();

#define SIZE_BASE 1720          /* message size: this + number of the game */
#define QUOTA 2000              /* bytes the mailbox can hold */

static unsigned short in_chan = 0, out_chan = 0;

static void set_desc(struct dsc$descriptor_s *d, char *text, int len)
{
    d->dsc$w_length = len;
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = text;
}

/* One number about a device, -1 = not available */
static int device_info(int chan, char *name, int code)
{
    struct { unsigned short len, code; int *buf, *ret; int end; } item;
    struct dsc$descriptor_s dev;
    unsigned short iosb[4];
    int value, status;

    value = 0;
    item.len = 4;
    item.code = code;
    item.buf = &value;
    item.ret = 0;
    item.end = 0;
    if (name != NULL) {
        set_desc(&dev, name, strlen(name));
        status = sys$getdviw(0, 0, &dev, &item, iosb, 0, 0, 0);
    } else {
        status = sys$getdviw(0, chan, 0, &item, iosb, 0, 0, 0);
    }
    return (status & 1) && (iosb[0] & 1) ? value : -1;
}

static void user_name(int uic, char *text)
{
    struct dsc$descriptor_s d;
    unsigned short len;

    len = 0;
    set_desc(&d, text, 31);
    if (sys$idtoasc(uic, &len, &d, 0, 0, 0) & 1)
        text[len] = 0;
    else
        sprintf(text, "[%o,%o]", uic >> 16 & 0xFFFF, uic & 0xFFFF);
}

static int box_list(struct pr_game *list, int max)
{
    static char pattern[] = "*MBA*";
    struct dsc$descriptor_s want, found;
    unsigned int context[2];
    unsigned short len;
    char name[65], *p;
    int n;

    n = 0;
    context[0] = context[1] = 0;
    set_desc(&want, pattern, sizeof(pattern) - 1);
    set_desc(&found, name, 64);
    while (n < max &&
           (sys$device_scan(&found, &len, &want, 0, context) & 1)) {
        name[len] = 0;
        p = strrchr(name, 'A');
        if (p == NULL ||
            device_info(0, name, DVI$_DEVBUFSIZ) != SIZE_BASE + game_id ||
            device_info(0, name, DVI$_REFCNT) != 1)
            continue;           /* not ours, or somebody has joined */
        sprintf(list[n].where, "%d", atoi(p + 1));
        if (strcmp(list[n].where, own) == 0)
            continue;
        user_name(device_info(0, name, DVI$_OWNUIC), list[n].who);
        n++;
    }
    return n;
}

static int box_create(void)
{
    int status;

    /* Protection 0: every user may read and write */
    status = sys$crembx(0, &in_chan, SIZE_BASE + game_id, QUOTA, 0, 0, 0);
    if (!(status & 1)) {
        in_chan = 0;
        sprintf(error, "Cannot create a mailbox, status %%X%08X", status);
        return 0;
    }
    sprintf(own, "%d", device_info(in_chan, NULL, DVI$_UNIT));
    return 1;
}

/* Channel to a mailbox of this game, 0 = failed */
static int box_find(char *where)
{
    struct dsc$descriptor_s dev;
    unsigned short chan;
    char name[32];

    sprintf(name, "_MBA%d:", atoi(where));
    set_desc(&dev, name, strlen(name));
    chan = 0;
    if (!(sys$assign(&dev, &chan, 0, 0) & 1))
        return 0;
    if (device_info(chan, NULL, DVI$_DEVBUFSIZ) == SIZE_BASE + game_id)
        return chan;
    (void)sys$dassgn(chan);
    return 0;
}

static int box_write(int chan, char *text)
{
    unsigned short iosb[4];
    int status;

    /* A full mailbox must not stop the program */
    (void)sys$setrwm(1);
    status = sys$qiow(0, chan, IO$_WRITEVBLK | IO$M_NOW, iosb, 0, 0,
                      text, strlen(text), 0, 0, 0, 0);
    (void)sys$setrwm(0);
    return (status & 1) && (iosb[0] & 1);
}

static int box_connect(char *where)
{
    out_chan = box_find(where);
    return out_chan != 0;
}

static int box_send(char *text)
{
    return box_write(out_chan, text);
}

static void box_refuse(char *where)
{
    int chan;

    chan = box_find(where);
    if (chan == 0)
        return;
    (void)box_write(chan, "N");
    (void)sys$dassgn(chan);
}

/* Next message and its sender, -1 = none */
static int box_read(char *buf, unsigned int *sender)
{
    unsigned short iosb[4];
    int status;

    status = sys$qiow(0, in_chan, IO$_READVBLK | IO$M_NOW, iosb, 0, 0,
                      buf, RAW - 1, 0, 0, 0, 0);
    if (!(status & 1) || !(iosb[0] & 1))
        return -1;
    buf[iosb[1]] = 0;
    *sender = iosb[2] | (unsigned int)iosb[3] << 16;
    return iosb[1];
}

/* The mailbox of the other side stays as long as we use it, but then its
   owner is missing among the users */
static int box_gone(void)
{
    return device_info(out_chan, NULL, DVI$_REFCNT) < 2;
}

/* Nobody else can see that the game is taken: VMS counts the users */
static void box_taken(void)
{
}

static void box_close(void)
{
    if (out_chan != 0)
        (void)sys$dassgn(out_chan);
    if (in_chan != 0)
        (void)sys$dassgn(in_chan);
    in_chan = out_chan = 0;
}
#else
#include <sys/types.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <dirent.h>

static int in_fd = -1, out_fd = -1;

static void set_name(struct sockaddr_un *a, char *where)
{
    memset((char *)a, 0, sizeof(*a));
    a->sun_family = AF_UNIX;
    sprintf(a->sun_path, "/tmp/pair%d.%d", game_id, atoi(where));
}

static int box_find(char *where)
{
    struct sockaddr_un a;
    int fd;

    set_name(&a, where);
    fd = socket(AF_UNIX, SOCK_DGRAM, 0);
    if (fd >= 0 && connect(fd, (struct sockaddr *)&a, sizeof(a)) == 0)
        return fd;
    if (fd >= 0)
        close(fd);
    return -1;
}

static int box_list(struct pr_game *list, int max)
{
    char prefix[16];
    struct dirent *e;
    DIR *d;
    int n, fd;

    n = 0;
    sprintf(prefix, "pair%d.", game_id);
    d = opendir("/tmp");
    while (d != NULL && n < max && (e = readdir(d)) != NULL) {
        if (strncmp(e->d_name, prefix, strlen(prefix)) != 0)
            continue;
        sprintf(list[n].where, "%d", atoi(e->d_name + strlen(prefix)));
        fd = box_find(list[n].where);
        if (fd < 0 || strcmp(list[n].where, own) == 0) {
            if (fd >= 0)
                close(fd);
            continue;
        }
        close(fd);
        strcpy(list[n++].who, "UNIX");
    }
    if (d != NULL)
        closedir(d);
    return n;
}

static int box_create(void)
{
    struct sockaddr_un a;

    sprintf(own, "%d", (int)getpid());
    set_name(&a, own);
    unlink(a.sun_path);
    in_fd = socket(AF_UNIX, SOCK_DGRAM, 0);
    if (in_fd >= 0 && bind(in_fd, (struct sockaddr *)&a, sizeof(a)) == 0)
        return 1;
    strcpy(error, "Cannot create a socket");
    return 0;
}

static int box_connect(char *where)
{
    out_fd = box_find(where);
    return out_fd >= 0;
}

static int box_send(char *text)
{
    return send(out_fd, text, strlen(text), MSG_DONTWAIT) >= 0;
}

static void box_refuse(char *where)
{
    int fd;

    fd = box_find(where);
    if (fd >= 0) {
        (void)send(fd, "N", 1, MSG_DONTWAIT);
        close(fd);
    }
}

static int box_read(char *buf, unsigned int *sender)
{
    long n;

    *sender = 0;
    n = recv(in_fd, buf, RAW - 1, MSG_DONTWAIT);
    if (n < 0)
        return -1;
    buf[n] = 0;
    return (int)n;
}

static int box_gone(void)
{
    return !box_send("K");      /* unknown kinds are ignored */
}

static void box_taken(void)
{
    struct sockaddr_un a;

    set_name(&a, own);
    unlink(a.sun_path);
}

static void box_close(void)
{
    if (in_fd >= 0) {
        box_taken();
        close(in_fd);
    }
    if (out_fd >= 0)
        close(out_fd);
    in_fd = out_fd = -1;
}
#endif

/* ---- The same on every system ---- */

void pr_init(int game)
{
    pr_close();
    game_id = game;
}

/* Look for games on another node. An empty name leads back to the own
   node. Waits until the other node has answered */
int pr_node(char *node, char *user, char *password)
{
    char buf[20];

    pr_close();
    error[0] = 0;
    if (*node == 0)
        return 1;
    if (!ln_open(node, user, password, "PAIRNET")) {
        strncpy(error, ln_error(), sizeof(error) - 1);
        return 0;
    }
    remote = 1;
    fars = founds = 0;
    sprintf(buf, "I%d", game_id);
    (void)ln_send(buf);
    return 1;
}

/* The list arrives by itself every two seconds */
static void far_list(void)
{
    char buf[LN_MAX], *p;

    while (ln_recv(buf)) {
        if (buf[0] == 'E') {
            memcpy((char *)far, (char *)found, sizeof(far));
            fars = founds;
            founds = 0;
        } else if (buf[0] == 'G' && founds < 9) {
            p = strchr(buf, ' ');
            if (p == NULL)
                continue;
            *p++ = 0;
            sprintf(found[founds].where, "%d", atoi(buf + 1));
            strncpy(found[founds].who, p, 31);
            found[founds++].who[31] = 0;
        }
    }
    if (!ln_up()) {
        strcpy(error, "The connection to the other node has ended");
        state = PR_LOST;
    }
}

int pr_list(struct pr_game *list, int max)
{
    int i;

    if (!remote)
        return box_list(list, max);
    far_list();
    for (i = 0; i < fars && i < max; i++)
        list[i] = far[i];
    return i;
}

/* Like pr_recv, for a game on another node */
static int far_recv(char *text)
{
    char buf[LN_MAX];

    while ((state == PR_JOINING || state == PR_LINKED) && ln_recv(buf)) {
        if (buf[0] == 'Y' && state == PR_JOINING) {
            state = PR_LINKED;
            return 0;
        } else if (buf[0] == 'N' || buf[0] == 'B') {
            state = PR_LOST;
        } else if (buf[0] == 'D' && strlen(buf + 1) < PR_TEXT) {
            strcpy(text, buf + 1);
            return 1;
        }
    }
    if (state != PR_NONE && !ln_up())
        state = PR_LOST;
    return 0;
}

static int start(void)
{
    pr_close();
    error[0] = 0;
    peer = 0;
    if (box_create())
        return 1;
    pr_close();
    return 0;
}

int pr_open(void)
{
    if (!start())
        return 0;
    state = PR_WAITING;
    return 1;
}

int pr_join(char *where)
{
    char buf[40];

    if (remote) {
        sprintf(buf, "J%.30s", where);
        state = PR_JOINING;
        if (!ln_send(buf))
            state = PR_LOST;
        return 1;
    }
    if (!start())
        return 0;
    sprintf(buf, "H%s", own);
    if (!box_connect(where) || !box_send(buf)) {
        pr_close();
        strcpy(error, "This game does not exist any more");
        return 0;
    }
    since = time(NULL);
    state = PR_JOINING;
    return 1;
}

int pr_send(char *text)
{
    char buf[PR_TEXT + 1];

    if (state != PR_LINKED || strlen(text) >= PR_TEXT)
        return 0;
    buf[0] = 'D';
    strcpy(buf + 1, text);
    return remote ? ln_send(buf) : box_send(buf);
}

static void hello(char *where, unsigned int sender)
{
    if (state != PR_WAITING) {
        box_refuse(where);
    } else if (box_connect(where)) {
        if (box_send("Y")) {
            peer = sender;
            since = time(NULL);
            state = PR_LINKED;
            box_taken();
        }
    }
}

int pr_recv(char *text)
{
    char buf[RAW];
    unsigned int sender;
    int gone;

    if (remote)
        return far_recv(text);
    gone = 0;
    while (state == PR_WAITING || state == PR_JOINING ||
           state == PR_LINKED) {
        if (box_read(buf, &sender) < 0) {
            if (gone) {
                state = PR_LOST;
            } else if (state == PR_JOINING) {
                if (time(NULL) - since <= JOIN_SECS)
                    return 0;
                state = PR_LOST;
            } else if (state == PR_LINKED && time(NULL) != since) {
                since = time(NULL);
                gone = box_gone();      /* read what is left first */
            } else {
                return 0;
            }
        } else if (buf[0] == 'H') {
            hello(buf + 1, sender);
            if (state == PR_LINKED)
                return 0;       /* let the caller notice it first */
        } else if (state == PR_JOINING) {
            if (buf[0] == 'Y') {
                peer = sender;
                state = PR_LINKED;
                box_taken();
                return 0;
            } else if (buf[0] == 'N') {
                state = PR_LOST;
            }
        } else if (state == PR_LINKED && sender == peer) {
            if (buf[0] == 'B') {
                state = PR_LOST;
            } else if (buf[0] == 'D' && strlen(buf + 1) < PR_TEXT) {
                strcpy(text, buf + 1);
                return 1;
            }
        }
    }
    return 0;
}

int pr_state(void)
{
    return state;
}

void pr_close(void)
{
    if (remote)
        ln_close();             /* PAIRNET notices that */
    else if (state == PR_LINKED)
        (void)box_send("B");
    remote = 0;
    box_close();
    own[0] = 0;
    state = PR_NONE;
}

char *pr_where(void)
{
    return own;
}

char *pr_error(void)
{
    return error;
}
$$END$$
$ WRITE SYS$OUTPUT "NETLINK.H"
$ CREATE NETLINK.H
$ DECK/DOLLARS="$$END$$"
/*
 * NETLINK.H - a connection to a program on another node (DECnet)
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#ifndef NETLINK_H
#define NETLINK_H

#define LN_MAX 200              /* longest message, including the 0 */

/* All return 0 when they fail */
int   ln_open(char *node, char *user, char *password, char *task);
int   ln_accept(void);          /* in the program that was called */
int   ln_send(char *text);      /* never waits */
int   ln_recv(char *text);      /* 1 = a message has arrived. Never waits */
int   ln_up(void);              /* 1 = connected */
void  ln_close(void);
char *ln_error(void);           /* why ln_open failed */

#endif
$$END$$
$ WRITE SYS$OUTPUT "NETLINK.C"
$ CREATE NETLINK.C
$ DECK/DOLLARS="$$END$$"
/*
 * NETLINK.C - a connection to a program on another node (DECnet)
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 *
 * ln_open connects to NODE"USER PASSWORD"::"TASK=name". The other node
 * then runs the object of that name or, if there is none, name.COM in the
 * login directory of the user. The program there calls ln_accept. This
 * needs no privilege except NETMBX. On Unix, for tests, the program is
 * started on the same computer.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "netlink.h"

/* Detect VMS: VAX C or DEC C (VAX, AXP) */
#ifdef VMS
#define ON_VMS 1
#else
#ifdef VAXC
#define ON_VMS 1
#else
#ifdef __VMS
#define ON_VMS 1
#endif
#endif
#endif

static int up = 0;
static char error[100] = "";

/* Copies in capitals, 0 = characters that do not belong there */
static int copy_part(char *to, char *from, int max, int any)
{
    int c;

    for (; (c = *from & 0xFF) != 0; from++) {
        if (max-- <= 0 || c <= ' ' || c > 126 || c == '"')
            return 0;
        if (!any && !isalnum(c) && c != '$' && c != '_' && c != '.')
            return 0;
        *to++ = (char)(islower(c) ? toupper(c) : c);
    }
    *to = 0;
    return 1;
}

#ifdef ON_VMS
#include <iodef.h>
#include <descrip.h>
extern int sys$assign();
extern int sys$dassgn();
extern int sys$getmsg();
extern int sys$qio();

#define FLAG_IN  10             /* event flags */
#define FLAG_OUT 11
#define SLOTS    8              /* messages on their way */

static unsigned short chan = 0;
static char in_buf[LN_MAX];
static unsigned short in_iosb[4];
static char out_buf[SLOTS][LN_MAX];
static unsigned short out_iosb[SLOTS][4];

static void set_desc(struct dsc$descriptor_s *d, char *text, int len)
{
    d->dsc$w_length = len;
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = text;
}

/* A read is always waiting, in_iosb changes when it is done */
static void read_next(void)
{
    in_iosb[0] = 0;
    if (!(sys$qio(FLAG_IN, chan, IO$_READVBLK, in_iosb, 0, 0,
                  in_buf, LN_MAX - 1, 0, 0, 0, 0) & 1))
        up = 0;
}

static int link_open(char *name)
{
    struct dsc$descriptor_s d;
    unsigned short len;
    int i, status;

    set_desc(&d, name, strlen(name));
    status = sys$assign(&d, &chan, 0, 0);
    if (!(status & 1)) {
        chan = 0;
        len = 0;
        set_desc(&d, error, sizeof(error) - 1);
        (void)sys$getmsg(status, &len, &d, 1, 0);
        error[len] = 0;
        return 0;
    }
    for (i = 0; i < SLOTS; i++)
        out_iosb[i][0] = 1;
    up = 1;
    read_next();
    return up;
}

int ln_accept(void)
{
    ln_close();
    return link_open("SYS$NET");
}

static int link_call(char *node, char *user, char *password, char *task)
{
    char name[160];

    if (*user)
        sprintf(name, "%s\"%s %s\"::\"TASK=%s\"", node, user, password,
                task);
    else
        sprintf(name, "%s::\"TASK=%s\"", node, task);
    return link_open(name);
}

int ln_send(char *text)
{
    int i, len;

    len = strlen(text);
    if (!up || len >= LN_MAX)
        return 0;
    for (i = 0; i < SLOTS; i++)
        if (out_iosb[i][0] != 0 && !(out_iosb[i][0] & 1))
            up = 0;             /* an earlier message has failed */
    for (i = 0; i < SLOTS && out_iosb[i][0] == 0; i++)
        ;
    if (!up || i == SLOTS)
        return 0;
    strcpy(out_buf[i], text);
    out_iosb[i][0] = 0;
    if (!(sys$qio(FLAG_OUT, chan, IO$_WRITEVBLK, out_iosb[i], 0, 0,
                  out_buf[i], len, 0, 0, 0, 0) & 1)) {
        out_iosb[i][0] = 1;
        up = 0;
    }
    return up;
}

int ln_recv(char *text)
{
    if (!up || in_iosb[0] == 0)
        return 0;
    if (!(in_iosb[0] & 1)) {
        up = 0;
        return 0;
    }
    in_buf[in_iosb[1]] = 0;
    strcpy(text, in_buf);
    read_next();
    return 1;
}

void ln_close(void)
{
    if (chan != 0)
        (void)sys$dassgn(chan);
    chan = 0;
    up = 0;
}
#else
#include <sys/types.h>
#include <sys/socket.h>
#include <signal.h>
#include <unistd.h>

static int fd = -1;

int ln_accept(void)
{
    fd = 3;
    up = 1;
    return 1;
}

static int link_call(char *node, char *user, char *password, char *task)
{
    char path[80], *p;
    int pair[2];

    (void)user;
    /* For tests: node NOWHR does not exist, a password must be PASS */
    if (strcmp(node, "NOWHR") == 0 ||
        (*password && strcmp(password, "PASS") != 0)) {
        strcpy(error, "login information invalid at remote node");
        return 0;
    }
    if (socketpair(AF_UNIX, SOCK_SEQPACKET, 0, pair) != 0)
        return 0;
    signal(SIGCHLD, SIG_IGN);
    sprintf(path, "./%s", task);
    for (p = path; *p; p++)
        *p = (char)tolower(*p);
    if (fork() == 0) {
        close(pair[0]);
        (void)dup2(pair[1], 3);
        execl(path, path, (char *)NULL);
        _exit(1);
    }
    close(pair[1]);
    fd = pair[0];
    up = 1;
    return 1;
}

int ln_send(char *text)
{
    if (!up || strlen(text) >= LN_MAX)
        return 0;
    if (send(fd, text, strlen(text), MSG_DONTWAIT | MSG_NOSIGNAL) < 0)
        up = 0;
    return up;
}

int ln_recv(char *text)
{
    long n;

    if (!up)
        return 0;
    n = recv(fd, text, LN_MAX - 1, MSG_DONTWAIT);
    if (n == 0)
        up = 0;
    if (n <= 0)
        return 0;
    text[n] = 0;
    return 1;
}

void ln_close(void)
{
    if (fd >= 0)
        close(fd);
    fd = -1;
    up = 0;
}
#endif

int ln_open(char *node, char *user, char *password, char *task)
{
    char n[32], u[33], p[33];

    ln_close();
    error[0] = 0;
    if (*node == 0 || !copy_part(n, node, 31, 0) ||
        !copy_part(u, user, 32, 0) || !copy_part(p, password, 32, 1)) {
        strcpy(error, "Not a valid node, user or password");
        return 0;
    }
    return link_call(n, u, p, task);
}

int ln_up(void)
{
    return up;
}

char *ln_error(void)
{
    return error;
}
$$END$$
$ WRITE SYS$OUTPUT "LOBBY.H"
$ CREATE LOBBY.H
$ DECK/DOLLARS="$$END$$"
/*
 * LOBBY.H - start screen for games with two players: open a game, find
 * one, join it. Needs SIDLIB and PAIRLIB.
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#ifndef LOBBY_H
#define LOBBY_H

#define LB_NAME 12              /* longest name of a player */

/* Opens the screen, result as from st_open. program = name to RUN */
int   lb_start(int game, char *program);
/* draw must begin with st_clear and use the lines 0 to 8. 1 = a second
   player is there, 0 = quit. *opened = 1 if this side opened the game */
int   lb_run(void (*draw)(int tick), int *opened);
char *lb_name(void);            /* user name of this player */
void  lb_middle(int y, char *text, int attr);

#endif
$$END$$
$ WRITE SYS$OUTPUT "LOBBY.C"
$ CREATE LOBBY.C
$ DECK/DOLLARS="$$END$$"
/*
 * LOBBY.C - start screen for games with two players
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "sidlib.h"
#include "pairlib.h"
#include "lobby.h"

static int mode;                /* result of st_open */
static int tick = 0;
static char *program = "";
static char node[8];            /* where we look for games, "" = here */
static char note[81];

int lb_start(int game, char *prog)
{
    program = prog;
    mode = st_open();
    if (mode == ST_NOTERM)
        printf("%s needs a terminal.\n", program);
    else
        pr_init(game);
    return mode;
}

char *lb_name(void)
{
    static char name[LB_NAME + 1];
    char *s;
    int i;

    s = getenv("USER");
    if (s == NULL || *s == 0)
        s = "PLAYER";
    for (i = 0; i < LB_NAME && s[i]; i++)
        name[i] = s[i];
    name[i] = 0;
    return name;
}

void lb_middle(int y, char *s, int attr)
{
    st_put((ST_COLS - (int)strlen(s)) / 2, y, s, attr);
}

/* One line of input at line y. 0 = given up with ESC or CTRL/C */
static int input(int y, char *label, char *text, int max, int hidden)
{
    char buf[80];
    int c, n;

    text[0] = 0;
    for (n = 0; ; ) {
        for (c = 0; c < n; c++)
            buf[c] = hidden ? '*' : text[c];
        strcpy(buf + n, "_                                ");
        st_put(20, y, label, ST_WHITE | ST_BOLD);
        st_put(32, y, buf, ST_YELLOW | ST_BOLD);
        st_show();
        st_frame(50);
        while ((c = st_key()) != ST_NOKEY) {
            if (c == 13) {
                st_put(32 + n, y, " ", 0);
                return 1;
            }
            if (c == 27)
                return 0;
            if ((c == 127 || c == 8) && n > 0)
                n--;
            else if (c > ' ' && c < 127 && n < max)
                text[n++] = (char)c;
            text[n] = 0;
        }
        if (st_break())
            return 0;
    }
}

/* Look for games on another node; the own one if nothing is entered */
static void choose_node(void (*draw)(int tick))
{
    char user[33], password[33];

    node[0] = user[0] = password[0] = 0;
    draw(tick);
    lb_middle(10, "Join a game on another node", ST_WHITE | ST_BOLD);
    lb_middle(17, "Leave the user empty if PAIRNET is an object there",
           ST_WHITE);
    lb_middle(18, "or if you have a proxy account", ST_WHITE);
    lb_middle(22, "RETURN next   ESC back", ST_WHITE);
    if (input(12, "Node:", node, 6, 0) && node[0] &&
        input(13, "User:", user, 12, 0) &&
        (user[0] == 0 || input(14, "Password:", password, 31, 1))) {
        lb_middle(20, "Connecting ...", ST_YELLOW | ST_BOLD);
        st_show();
        if (pr_node(node, user, password)) {
            note[0] = 0;
        } else {
            strcpy(note, pr_error());
            node[0] = 0;
        }
    } else {
        node[0] = 0;
        (void)pr_node("", "", "");
    }
    memset(password, 0, sizeof(password));
}

/* 1 = connected */
int lb_run(void (*draw)(int tick), int *opened)
{
    struct pr_game list[9];
    char buf[120], text[PR_TEXT];
    long next;
    int games, c, i;

    games = 0;
    next = 0;
    text[0] = 0;
    note[0] = 0;
    node[0] = 0;
    *opened = 0;
    for (;;) {
        /* A message would be too early here, but this drives the state */
        i = pr_state();
        if (i == PR_WAITING || i == PR_JOINING)
            (void)pr_recv(text);
        i = pr_state();
        if (i == PR_LINKED)
            return 1;
        if (i == PR_LOST) {
            strcpy(note, *pr_error() ? pr_error() :
                   "Somebody else was faster, or nobody answered.");
            pr_close();
            node[0] = 0;
            games = 0;
        }
        if (i == PR_NONE && st_ms() >= next) {
            games = pr_list(list, 9);
            next = st_ms() + 2000;
        }
        draw(tick);
        if (i == PR_WAITING) {
            sprintf(buf, "Your game is open, number %s", pr_where());
            lb_middle(12, buf, ST_YELLOW | ST_BOLD);
            sprintf(buf, "Waiting for the second player: RUN %.20s at "
                    "another terminal", program);
            lb_middle(14, buf, ST_WHITE);
            lb_middle(22, "Q back", ST_WHITE);
        } else if (i == PR_JOINING) {
            lb_middle(12, "Connecting ...", ST_YELLOW | ST_BOLD);
        } else {
            sprintf(buf, "%s%s%s", games ? "Open games" :
                    "There is no open game yet", node[0] ? " on node " : "",
                    node);
            lb_middle(10, buf, ST_WHITE | ST_BOLD);
            for (c = 0; c < games; c++) {
                sprintf(buf, "%d   %-12.12s  (number %s)", c + 1,
                        list[c].who, list[c].where);
                st_put(26, 11 + c, buf, ST_GREEN | ST_BOLD);
            }
            lb_middle(21, note, ST_RED | ST_BOLD);
            lb_middle(22, games ?
                   "O open a new game   1-9 join   N other node   Q quit" :
                   "O open a new game   N other node   Q quit",
                   ST_YELLOW | ST_BOLD);
            if (mode != ST_SOUND)
                lb_middle(23, "(no sound: this terminal is not SIDTERM)",
                       ST_BLUE);
        }
        st_show();
        st_frame(50);
        tick++;
        while ((c = st_key()) != ST_NOKEY) {
            if (c == 'r' || c == 'R')
                st_redraw();
            if (i == PR_WAITING || i == PR_JOINING) {
                if (c == 'q' || c == 'Q')
                    pr_close();
            } else if (c == 'q' || c == 'Q') {
                return 0;
            } else if (c == 'n' || c == 'N') {
                choose_node(draw);
                games = 0;
            } else if (c == 'o' || c == 'O') {
                node[0] = 0;
                *opened = pr_open();
                strcpy(note, *opened ? "" : pr_error());
            } else if (c >= '1' && c < '1' + games) {
                *opened = 0;
                strcpy(note, pr_join(list[c - '1'].where) ? "" :
                       pr_error());
            } else {
                continue;
            }
            next = 0;
            break;
        }
        if (st_break())
            return 0;
    }
}
$$END$$
$ WRITE SYS$OUTPUT "JELLYFISH.C"
$ CREATE JELLYFISH.C
$ DECK/DOLLARS="$$END$$"
/*
 * JELLYFISH.C - Jellyfish Alarm: space jellyfish drift towards the reef.
 * A game for SIDTERM, using SIDLIB.
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#include <stdio.h>
#include <string.h>
#include "sidlib.h"

#define FRAME      50           /* ms, that is 20 frames per second */
#define FINE       256          /* parts per screen line */
#define TOP        1            /* first line of the playing field */
#define REEF       23           /* line of the reef */
#define BOAT_Y     21
#define BOAT_W     7
#define BOATS      3
#define EXTRA_BOAT 2500         /* one more boat every so many points */

#define MAX_JELLY  24
#define MAX_LARVA  8
#define MAX_SHOT   6
#define MAX_STING  8
#define MAX_PUFF   10

/* Kinds */
#define MOON       0            /* moon jelly */
#define FIRE       1            /* fire jelly, splits into two larvae */
#define GLASS      2            /* glass jelly, mostly hard to see */

struct jelly { int alive, kind, group, place, x, y; };
struct thing { int alive, x, y, dx, age; };

static struct jelly jelly[MAX_JELLY];
static struct thing larva[MAX_LARVA], shot[MAX_SHOT], sting[MAX_STING];
static struct thing puff[MAX_PUFF], bottle;

static int jellies, wave, boats, boat_x, boat_dir, twin, pulse, tick;
static int base, wave_size;
static long score, record = 0, next_boat;
static int sound;
static int leave = 0;           /* 1 = Q was pressed */

/* ---- Sounds ---- */

static struct sid_step snd_shot[] = {
    { 110, 1500, 420, SID_SAWTOOTH }, { 0, 0, 0, 0 } };
static struct sid_step snd_pop[] = {
    { 60, 500, 1700, SID_NOISE }, { 90, 2200, 700, SID_NOISE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_split[] = {
    { 70, 900, 2600, SID_NOISE }, { 70, 900, 2600, SID_NOISE },
    { 80, 900, 2600, SID_NOISE }, { 0, 0, 0, 0 } };
static struct sid_step snd_blub[] = {
    { 80, 95, 210, SID_TRIANGLE }, { 0, 0, 0, 0 } };
static struct sid_step snd_blob[] = {
    { 80, 75, 165, SID_TRIANGLE }, { 0, 0, 0, 0 } };
static struct sid_step snd_pulse[] = {
    { 700, 1400, 90, SID_PULSE }, { 0, 0, 0, 0 } };
static struct sid_step snd_bottle[] = {
    { 70, 880, 0, SID_TRIANGLE }, { 70, 1175, 0, SID_TRIANGLE },
    { 70, 988, 0, SID_TRIANGLE }, { 180, 1480, 0, SID_TRIANGLE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_sunk[] = {
    { 250, 3000, 900, SID_NOISE }, { 700, 900, 150, SID_NOISE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_wave[] = {
    { 110, 220, 0, SID_PULSE }, { 110, 330, 0, SID_PULSE },
    { 110, 294, 0, SID_PULSE }, { 260, 440, 0, SID_PULSE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_over[] = {
    { 220, 330, 0, SID_PULSE }, { 220, 277, 0, SID_PULSE },
    { 220, 247, 0, SID_PULSE }, { 800, 165, 110, SID_PULSE },
    { 0, 0, 0, 0 } };

/* Voice 1: boat, voice 2: hits, voice 3: jellyfish */
static void sound_setup(void)
{
    sid_quiet();
    sid_volume(13);
    sid_pulse(1, 1400);
    sid_env(1, 0, 6, 7, 5);
    sid_env(2, 0, 7, 8, 8);
    sid_env(3, 1, 6, 9, 5);
}

/* ---- Helpers ---- */

static long seed = 4711;

static int dice(int n)          /* 0 to n-1 */
{
    seed = (seed * 171L + 11213L) % 53125L;
    return (int)(seed * n / 53125L);
}

/* Sine: 64 steps per circle, result -64 to 64 */
static int wobble(int a)
{
    static int quarter[] = { 0, 6, 12, 19, 24, 30, 36, 41, 45, 49, 53, 56,
                             59, 61, 63, 64, 64 };
    int i, v;

    a &= 63;
    i = a & 31;
    v = quarter[i <= 16 ? i : 32 - i];
    return a < 32 ? v : -v;
}

/* Rounds negative numbers the same way on every machine */
static int scaled(int v, int size)
{
    return (v * size + 64 * 64 + 32) / 64 - 64;
}

static struct thing *add(struct thing *t, int max, int x, int y, int dx)
{
    int i;

    for (i = 0; i < max; i++, t++)
        if (!t->alive) {
            t->alive = 1;
            t->x = x;
            t->y = y;
            t->dx = dx;
            t->age = 0;
            return t;
        }
    return NULL;
}

static void points(int n)
{
    score += n;
    if (score > record)
        record = score;
    if (score >= next_boat) {
        next_boat += EXTRA_BOAT;
        boats++;
        sid_play(3, snd_bottle);
    }
}

/* ---- Waves ---- */

/* Three formations in turn: chains, rings, curtains */
static void jelly_place(struct jelly *j)
{
    int row, g, p;

    row = base / FINE;
    g = j->group;
    p = j->place;
    switch (wave % 3) {
    case 1:                     /* chains, winding against each other */
        j->x = 9 + p * 9 + scaled(wobble(tick / 2 + g * 32), 8);
        j->y = row + g * 5 + 1 + scaled(wobble(tick + p * 9), 1);
        break;
    case 2:                     /* rings, turning */
        j->x = 12 + g * 25 + scaled(wobble(tick / 3), 3) +
               scaled(wobble((g & 1 ? -tick : tick) + p * 64 / 6 + 16), 9);
        j->y = row + 4 + scaled(wobble((g & 1 ? -tick : tick) +
                                       p * 64 / 6), 4);
        break;
    default:                    /* curtains, swinging wider below */
        j->x = 7 + g * 12 + scaled(wobble(tick - p * 8), (p + 1) * 2);
        j->y = row + p * 3;
        break;
    }
}

static void wave_start(void)
{
    static int groups[] = { 6, 2, 3 }, places[] = { 3, 7, 6 };
    struct jelly *j;
    int g, p;

    jellies = 0;
    memset((char *)jelly, 0, sizeof(jelly));
    memset((char *)larva, 0, sizeof(larva));
    memset((char *)shot, 0, sizeof(shot));
    memset((char *)sting, 0, sizeof(sting));
    memset((char *)puff, 0, sizeof(puff));
    bottle.alive = 0;
    base = (TOP + 1) * FINE;
    pulse = 1;
    for (g = 0; g < groups[wave % 3]; g++)
        for (p = 0; p < places[wave % 3]; p++) {
            j = &jelly[jellies++];
            j->alive = 1;
            j->group = g;
            j->place = p;
            j->kind = MOON;
            if (wave >= 2 && (p + g) % 3 == 1)
                j->kind = FIRE;
            if (wave >= 3 && (p + g) % 4 == 2)
                j->kind = GLASS;
            jelly_place(j);
        }
    wave_size = jellies;
}

/* ---- Drawing ---- */

static void draw_jelly(struct jelly *j)
{
    static char *top[] = { "(o_o)", "{^^^}", "<: :>" };
    static char *leg1[] = { "/|/|/", ")()()", "':':'" };
    static char *leg2[] = { "\\|\\|\\", "()()(", ":':':" };
    static int color[] = { ST_CYAN, ST_RED | ST_BOLD, ST_WHITE | ST_BOLD };
    int beat;

    beat = (tick / 6 + j->place) & 3;
    if (j->kind == GLASS && beat != 0) {
        st_put(j->x, j->y, " . .", ST_BLUE);
        return;
    }
    st_put(j->x, j->y, top[j->kind], color[j->kind]);
    st_put(j->x, j->y + 1, beat & 1 ? leg1[j->kind] : leg2[j->kind],
           color[j->kind]);
}

static void draw_boat(int x)
{
    st_put(x + 2, BOAT_Y, twin > 0 ? "i_i" : "_i_", ST_YELLOW | ST_BOLD);
    st_put(x, BOAT_Y + 1, "\\_____/", ST_YELLOW | ST_BOLD);
}

static void draw_reef(void)
{
    int x;

    /* a = checkerboard, q = line */
    for (x = 0; x < ST_COLS; x += 10)
        st_put(x, REEF, x % 20 ? "aaqqaaaaqa" : "aqaaaqqaaa",
               ST_GREEN | ST_GRAPH);
}

static void draw_all(int show_boat)
{
    static int star_x[] = { 5, 14, 23, 31, 44, 52, 61, 70, 76, 37 };
    static int star_y[] = { 6, 15, 9, 18, 4, 13, 19, 8, 16, 11 };
    char buf[81];
    int i;

    st_clear();
    for (i = 0; i < 10; i++)
        st_put(star_x[i], star_y[i], ".", ST_BLUE);
    sprintf(buf, "SCORE %05ld   RECORD %05ld   WAVE %-3d   BOATS %-2d",
            score, record, wave, boats);
    st_put(1, 0, buf, ST_WHITE);
    st_put(57, 0, pulse ? "SONIC BLAST: X" : "SONIC BLAST: -",
           pulse ? ST_GREEN | ST_BOLD : ST_WHITE);
    draw_reef();
    for (i = 0; i < MAX_JELLY; i++)
        if (jelly[i].alive)
            draw_jelly(&jelly[i]);
    for (i = 0; i < MAX_LARVA; i++)
        if (larva[i].alive)
            st_put(larva[i].x, larva[i].y, tick & 4 ? "}*{" : "{*}",
                   ST_MAGENTA | ST_BOLD);
    if (bottle.alive)
        st_put(bottle.x, bottle.y, bottle.dx > 0 ? "[~~]=" : "=[~~]",
               ST_GREEN | ST_BOLD);
    for (i = 0; i < MAX_STING; i++)
        if (sting[i].alive)
            st_put(sting[i].x, sting[i].y, tick & 2 ? "(" : ")", ST_MAGENTA);
    for (i = 0; i < MAX_SHOT; i++)
        if (shot[i].alive)
            st_put(shot[i].x, shot[i].y, "^", ST_WHITE | ST_BOLD);
    for (i = 0; i < MAX_PUFF; i++)
        if (puff[i].alive)
            st_put(puff[i].x, puff[i].y,
                   puff[i].age < 3 ? " *o* " : "o . o", ST_YELLOW);
    if (show_boat)
        draw_boat(boat_x);
}

static void middle(int y, char *s, int attr)
{
    st_put((ST_COLS - (int)strlen(s)) / 2, y, s, attr);
}

/* ---- One step of the game ---- */

static void fire(void)
{
    int i, n;

    for (n = 0, i = 0; i < MAX_SHOT; i++)
        n += shot[i].alive;
    if (n >= (twin > 0 ? 5 : 3))
        return;
    if (twin > 0) {
        (void)add(shot, MAX_SHOT, boat_x + 2, BOAT_Y - 1, 0);
        (void)add(shot, MAX_SHOT, boat_x + 4, BOAT_Y - 1, 0);
    } else {
        (void)add(shot, MAX_SHOT, boat_x + 3, BOAT_Y - 1, 0);
    }
    sid_play(1, snd_shot);
}

/* Sonic blast: pushes all jellyfish back, once per wave */
static void blast(void)
{
    if (!pulse)
        return;
    pulse = 0;
    base -= 4 * FINE;
    if (base < TOP * FINE)
        base = TOP * FINE;
    memset((char *)sting, 0, sizeof(sting));
    memset((char *)larva, 0, sizeof(larva));
    sid_play(1, snd_pulse);
}

static void hit_jelly(struct jelly *j)
{
    static int worth[] = { 10, 20, 40 };

    j->alive = 0;
    jellies--;
    points(worth[j->kind]);
    (void)add(puff, MAX_PUFF, j->x, j->y, 0);
    if (j->kind == FIRE) {
        (void)add(larva, MAX_LARVA, j->x, j->y + 1, -1);
        (void)add(larva, MAX_LARVA, j->x + 2, j->y + 1, 1);
        sid_play(2, snd_split);
    } else {
        sid_play(2, snd_pop);
    }
}

static int hits(int x, int y, int left, int top, int w, int h)
{
    return x >= left && x < left + w && y >= top && y < top + h;
}

static void move_shots(void)
{
    struct thing *s;
    int i, k;

    for (i = 0, s = shot; i < MAX_SHOT; i++, s++) {
        if (!s->alive)
            continue;
        if (--s->y < TOP) {
            s->alive = 0;
            continue;
        }
        for (k = 0; k < MAX_JELLY && s->alive; k++)
            if (jelly[k].alive &&
                hits(s->x, s->y, jelly[k].x, jelly[k].y, 5, 2)) {
                s->alive = 0;
                hit_jelly(&jelly[k]);
            }
        for (k = 0; k < MAX_LARVA && s->alive; k++)
            if (larva[k].alive &&
                hits(s->x, s->y, larva[k].x, larva[k].y, 3, 2)) {
                s->alive = larva[k].alive = 0;
                points(15);
                (void)add(puff, MAX_PUFF, larva[k].x - 1, larva[k].y, 0);
                sid_play(2, snd_pop);
            }
        if (s->alive && bottle.alive &&
            hits(s->x, s->y, bottle.x, bottle.y, 5, 1)) {
            s->alive = bottle.alive = 0;
            points(100);
            twin = 12000 / FRAME;
            sid_play(3, snd_bottle);
        }
    }
}

static int larva_left(void)
{
    int i;

    for (i = 0; i < MAX_LARVA; i++)
        if (larva[i].alive)
            return 1;
    return 0;
}

/* 1 = the boat was hit or a jellyfish reached the reef */
static int move_enemies(void)
{
    struct thing *t;
    int i, hit, speed;

    hit = 0;
    speed = 2 + wave;
    if (jellies * 2 <= wave_size)
        speed += speed / 2;
    if (jellies <= 3)
        speed *= 2;
    base += speed;
    for (i = 0; i < MAX_JELLY; i++)
        if (jelly[i].alive) {
            jelly_place(&jelly[i]);
            if (jelly[i].y >= BOAT_Y - 1)
                hit = 1;
        }

    if (jellies > 0 && dice(60) < 2 + wave) {
        i = dice(MAX_JELLY);
        if (jelly[i].alive && jelly[i].y < BOAT_Y - 6)
            (void)add(sting, wave + 2 < MAX_STING ? wave + 2 : MAX_STING,
                      jelly[i].x + 2, jelly[i].y + 2, 0);
    }
    for (i = 0, t = sting; i < MAX_STING; i++, t++) {
        if (!t->alive || ++t->age % 2)
            continue;
        if (++t->y >= REEF)
            t->alive = 0;
        else if (hits(t->x, t->y, boat_x + 2, BOAT_Y, 3, 1) ||
                 hits(t->x, t->y, boat_x, BOAT_Y + 1, BOAT_W, 1))
            hit = 1;
    }
    for (i = 0, t = larva; i < MAX_LARVA; i++, t++) {
        if (!t->alive || ++t->age % 3)
            continue;
        t->x += t->dx;
        if (t->x <= 0 || t->x >= ST_COLS - 3 || dice(12) == 0)
            t->dx = -t->dx;
        if (++t->y >= REEF)
            t->alive = 0;
        else if (t->y >= BOAT_Y && t->x + 2 >= boat_x &&
                 t->x < boat_x + BOAT_W)
            hit = 1;
    }
    for (i = 0; i < MAX_PUFF; i++)
        if (puff[i].alive && ++puff[i].age > 6)
            puff[i].alive = 0;

    /* Message in a bottle: 100 points and double shots for a while */
    if (bottle.alive) {
        if (tick % 2 == 0)
            bottle.x += bottle.dx;
        if (bottle.x < -4 || bottle.x > ST_COLS)
            bottle.alive = 0;
    } else if (dice(500) == 0) {
        i = dice(2);
        (void)add(&bottle, 1, i ? -4 : ST_COLS, TOP, i ? 1 : -1);
    }
    return hit;
}

/* Jellyfish bubble, faster when there are fewer of them */
static void bubble(void)
{
    static int wait = 0, high = 0;

    if (--wait > 0 || sid_busy(3))
        return;
    wait = 5 + jellies * 2 / 3;
    high = !high;
    sid_play(3, high ? snd_blub : snd_blob);
}

/* ---- Keys and flow of the game ---- */

/* Keep the picture for n frames; only Q works meanwhile */
static void linger(int n)
{
    int c;

    st_show();
    while (n-- > 0 && !leave && !st_break()) {
        st_frame(FRAME);
        while ((c = st_key()) != ST_NOKEY)
            if (c == 'q' || c == 'Q')
                leave = 1;
    }
}

/* A terminal does not report when a key is released. So the boat keeps
   moving after a key press until another direction or stop is pressed.
   0 = quit */
static int keys(void)
{
    int c;

    while ((c = st_key()) != ST_NOKEY)
        switch (c) {
        case ST_LEFT:  case 'a': case 'A': boat_dir = -1; break;
        case ST_RIGHT: case 'd': case 'D': boat_dir = 1; break;
        case ST_DOWN:  case 's': case 'S': boat_dir = 0; break;
        case ST_UP: case ' ': fire(); break;
        case 'x': case 'X': blast(); break;
        case 'p': case 'P':
            middle(12, "  PAUSED - press any key  ", ST_REVERSE);
            st_show();
            while (st_key() == ST_NOKEY && !st_break())
                st_frame(FRAME);
            break;
        case 'r': case 'R': st_redraw(); break;
        case 'q': case 'Q': leave = 1; break;
        }
    return !leave && !st_break();
}

static void sink(void)
{
    int i;

    sid_play(2, snd_sunk);
    boats--;
    boat_dir = 0;
    twin = 0;
    for (i = 0; i < 12 && !leave && !st_break(); i++) {
        draw_all(i & 1);
        if (!(i & 1))
            st_put(boat_x, BOAT_Y + 1, "~*~#~*~", ST_RED | ST_BOLD);
        linger(3);
    }
    memset((char *)sting, 0, sizeof(sting));
    memset((char *)larva, 0, sizeof(larva));
    base -= 8 * FINE;           /* room to breathe */
    if (base < TOP * FINE)
        base = TOP * FINE;
}

/* 0 = the player quit */
static int game(void)
{
    char buf[40];

    score = 0;
    next_boat = EXTRA_BOAT;
    boats = BOATS;
    boat_x = (ST_COLS - BOAT_W) / 2;
    boat_dir = 0;
    twin = 0;
    sound_setup();
    for (wave = 1; ; wave++) {
        wave_start();
        draw_all(1);
        sprintf(buf, "WAVE %d", wave);
        middle(17, buf, ST_YELLOW | ST_BOLD);
        sid_play(1, snd_wave);
        linger(30);
        while (jellies > 0 || larva_left()) {
            if (!keys())
                return 0;
            tick++;
            if (twin > 0)
                twin--;
            boat_x += boat_dir;
            if (boat_x < 0 || boat_x > ST_COLS - BOAT_W) {
                boat_x -= boat_dir;
                boat_dir = 0;
            }
            move_shots();
            if (move_enemies()) {
                sink();
                if (leave || st_break())
                    return 0;
                if (boats == 0)
                    return 1;
            }
            bubble();
            draw_all(1);
            st_show();
            st_frame(FRAME);
        }
        points(50 * wave);
    }
}

static int title(void)
{
    static struct jelly show[3];
    int c, i;

    for (;;) {
        st_clear();
        draw_reef();
        middle(3, "J E L L Y F I S H   A L A R M", ST_CYAN | ST_BOLD);
        middle(5, "Space jellyfish are drifting towards the reef. Stop them!",
               ST_WHITE);
        for (i = 0; i < 3; i++) {
            show[i].kind = i;
            show[i].place = i;
            show[i].x = 27;
            show[i].y = 7 + i * 3;
            draw_jelly(&show[i]);
        }
        st_put(36, 7, "Moon jelly     10 points", ST_WHITE);
        st_put(36, 10, "Fire jelly     20, splits into larvae", ST_WHITE);
        st_put(36, 13, "Glass jelly    40, hard to see", ST_WHITE);
        st_put(27, 16, "[~~]=", ST_GREEN | ST_BOLD);
        st_put(36, 16, "Bottle        100 and double shots", ST_WHITE);
        middle(18, "Arrows or A/D move, down arrow or S stops",
               ST_WHITE);
        middle(19, "Space shoots   X sonic blast   P pause   Q quit",
               ST_WHITE);
        middle(21, "PRESS SPACE TO START", ST_YELLOW | ST_BOLD);
        if (!sound)
            middle(22, "(no sound: this terminal is not SIDTERM)", ST_BLUE);
        st_show();
        st_frame(FRAME * 2);
        tick += 2;
        while ((c = st_key()) != ST_NOKEY) {
            if (c == 'q' || c == 'Q')
                return 0;
            if (c == 'r' || c == 'R')
                st_redraw();
            if (c == ' ') {
                seed = (seed + st_ms()) % 53125L;
                return 1;
            }
        }
        if (st_break())
            return 0;
    }
}

int main(void)
{
    sound = st_open();
    if (sound == ST_NOTERM) {
        printf("JELLYFISH needs a terminal.\n");
        return 1;
    }
    sound = sound == ST_SOUND;
    while (title() && game()) {
        draw_all(0);
        middle(10, "                          ", ST_REVERSE);
        middle(11, "     THE REEF IS LOST     ", ST_REVERSE);
        middle(12, "                          ", ST_REVERSE);
        sid_play(1, snd_over);
        linger(60);
        sid_quiet();
    }
    st_close();
    printf("Score: %ld   Record: %ld\n", score, record);
    return 1;                   /* 1 means success on VMS */
}
$$END$$
$ WRITE SYS$OUTPUT "FOGFLEET.C"
$ CREATE FOGFLEET.C
$ DECK/DOLLARS="$$END$$"
/*
 * FOGFLEET.C - Fog Fleet: two fleets search for each other in the fog.
 * The old pencil and paper game for two players at two terminals.
 * Uses SIDLIB for screen, keys and sound, PAIRLIB for the connection.
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "sidlib.h"
#include "pairlib.h"
#include "lobby.h"

#define FRAME   50              /* ms */
#define SIZE    10              /* squares per side */
#define SHIPS   7
#define NAME    LB_NAME
#define FLIGHT  14              /* frames until a shell arrives */
#define BURST   12              /* frames of splash or explosion */
#define GRID_Y  5               /* screen line of the first row */
#define OWN_X   5               /* screen column of the first square */
#define FOE_X   45

/* Phases */
#define PLACING 1               /* arranging the ships */
#define READY   2               /* waiting for the other fleet */
#define BATTLE  3
#define OVER    4

/* A square: what is known about it */
#define FOG     0
#define SPLASH  1               /* shot into the water */
#define CLEAR   2               /* must be water, next to a sunk ship */
#define HIT     3

struct ship { int x, y, down, len, hits, there; };

static int lengths[SHIPS] = { 5, 4, 3, 3, 2, 2, 2 };
static struct ship own[SHIPS], foe[SHIPS];
static int own_map[SIZE][SIZE], foe_map[SIZE][SIZE];

static int phase, my_turn, cur_x, cur_y, frames;
static int placing, down;       /* ship being placed and its direction */
static int foe_ready, foe_again, again, guest, rounds;
static int wins, losses, won;
static int side, shot_x, shot_y, flight, burst, asked, result;
static int asking;              /* 1 = "really leave?" */
static char me[NAME + 1], other[NAME + 1], note[81];
static int leave = 0;           /* 1 = end the program */

/* ---- Sounds ---- */

static struct sid_step snd_horn[] = {
    { 900, 98, 0, SID_SAWTOOTH }, { 350, 0, 0, 0 },
    { 1300, 73, 0, SID_SAWTOOTH }, { 0, 0, 0, 0 } };
static struct sid_step snd_shell[] = {
    { 80, 700, 200, SID_NOISE }, { 600, 1900, 420, SID_TRIANGLE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_splash[] = {
    { 90, 3200, 1500, SID_NOISE }, { 260, 1500, 500, SID_NOISE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_boom[] = {
    { 120, 1100, 500, SID_NOISE }, { 450, 500, 110, SID_NOISE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_sink[] = {
    { 300, 0, 0, 0 }, { 1100, 260, 45, SID_SAWTOOTH }, { 0, 0, 0, 0 } };
static struct sid_step snd_turn[] = {
    { 90, 1047, 0, SID_TRIANGLE }, { 160, 1397, 0, SID_TRIANGLE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_set[] = {
    { 60, 220, 160, SID_PULSE }, { 0, 0, 0, 0 } };
static struct sid_step snd_no[] = {
    { 110, 92, 0, SID_PULSE }, { 0, 0, 0, 0 } };
static struct sid_step snd_won[] = {
    { 140, 392, 0, SID_PULSE }, { 140, 523, 0, SID_PULSE },
    { 140, 659, 0, SID_PULSE }, { 280, 784, 0, SID_PULSE },
    { 140, 698, 0, SID_PULSE }, { 600, 1047, 0, SID_PULSE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_lost[] = {
    { 300, 294, 0, SID_PULSE }, { 300, 262, 0, SID_PULSE },
    { 300, 233, 0, SID_PULSE }, { 1000, 147, 110, SID_PULSE },
    { 0, 0, 0, 0 } };

/* Voice 1: signals, voice 2: hits, voice 3: fog horn and sinking */
static void sound_setup(void)
{
    sid_quiet();
    sid_volume(13);
    sid_pulse(1, 1600);
    sid_env(1, 1, 7, 8, 6);
    sid_env(2, 0, 8, 9, 9);
    sid_env(3, 6, 4, 12, 9);
    sid_filter(420, 6, 4, SID_LOWPASS);
}

/* ---- Helpers ---- */

static long seed = 1;

static int dice(int n)          /* 0 to n-1 */
{
    seed = (seed * 171L + 11213L) % 53125L;
    return (int)(seed * n / 53125L);
}

/* Name of a square, such as C7 */
static char *square(int x, int y)
{
    static char buf[32];

    sprintf(buf, "%c%d", 'A' + x, y + 1);
    return buf;
}

static int inside(int x, int y)
{
    return x >= 0 && x < SIZE && y >= 0 && y < SIZE;
}

/* ---- Fleets ---- */

/* Index of the ship on a square, -1 = none */
static int ship_at(struct ship *f, int x, int y)
{
    int i, dx, dy;

    for (i = 0; i < SHIPS; i++, f++) {
        if (!f->there)
            continue;
        dx = x - f->x;
        dy = y - f->y;
        if (f->down ? dx == 0 && dy >= 0 && dy < f->len :
                      dy == 0 && dx >= 0 && dx < f->len)
            return i;
    }
    return -1;
}

/* Ships must not touch each other, not even at the corners */
static int fits(int x, int y, int dn, int len)
{
    int i, j, ex, ey;

    ex = dn ? x : x + len - 1;
    ey = dn ? y + len - 1 : y;
    if (!inside(x, y) || !inside(ex, ey))
        return 0;
    for (j = y - 1; j <= ey + 1; j++)
        for (i = x - 1; i <= ex + 1; i++)
            if (ship_at(own, i, j) >= 0)
                return 0;
    return 1;
}

static void put_ship(struct ship *s, int x, int y, int dn, int len)
{
    s->x = x;
    s->y = y;
    s->down = dn;
    s->len = len;
    s->hits = 0;
    s->there = 1;
}

/* Places the remaining ships at random */
static void put_rest(void)
{
    int from, tries, x, y, d;

    from = placing;
    for (tries = 0; placing < SHIPS; tries++) {
        if (tries > 400) {      /* no room left: start again */
            if (tries > 4000)
                from = 0;
            while (placing > from)
                own[--placing].there = 0;
            if (tries > 4000)
                tries = 0;
        }
        x = dice(SIZE);
        y = dice(SIZE);
        d = dice(2);
        if (fits(x, y, d, lengths[placing])) {
            put_ship(&own[placing], x, y, d, lengths[placing]);
            placing++;
        }
    }
}

/* 1 = every ship is sunk. Of the other fleet only sunk ships are known */
static int all_sunk(struct ship *f)
{
    int i;

    for (i = 0; i < SHIPS; i++)
        if (!f[i].there || f[i].hits < f[i].len)
            return 0;
    return 1;
}

/* ---- Drawing ---- */

/* Part p of a ship, three characters wide */
static char *hull(struct ship *s, int p)
{
    if (s->down)
        return p == 0 ? "/^\\" : p == s->len - 1 ? "\\_/" : "|=|";
    return p == 0 ? "<==" : p == s->len - 1 ? "==>" : "=O=";
}

static void draw_part(struct ship *f, int i, int x, int y, int sx, int attr)
{
    st_put(sx + x * 3, GRID_Y + y,
           hull(&f[i], f[i].down ? y - f[i].y : x - f[i].x), attr);
}

/* Shell in the air, then splash or explosion */
static void draw_shot(int sx)
{
    static char *fly[] = { " . ", " o ", " O " };
    static char *water[] = { " * ", "\\|/", "( )", "~ ~" };
    static char *fire[] = { " * ", "*#*", "###", "\\#/" };
    int x, y;

    x = sx + shot_x * 3;
    y = GRID_Y + shot_y;
    if (flight > 0)
        st_put(x, y, fly[(FLIGHT - flight) * 3 / FLIGHT % 3],
               ST_YELLOW | ST_BOLD | ST_REVERSE);
    else if (burst > 0 && result == 0)
        st_put(x, y, water[(BURST - burst) * 4 / BURST % 4],
               ST_CYAN | ST_BOLD);
    else if (burst > 0)
        st_put(x, y, fire[(BURST - burst) * 4 / BURST % 4],
               ST_YELLOW | ST_BOLD | (burst & 2 ? ST_REVERSE : 0));
}

static void draw_fleet(int sx, struct ship *f)
{
    static char bars[] = "=====", gone[] = "xxxxx";
    int i, x, sunk;

    x = sx - 1;
    for (i = 0; i < SHIPS; i++) {
        sunk = f[i].there && f[i].hits >= f[i].len;
        st_put(x, GRID_Y + SIZE + 1, sunk ? gone + 5 - lengths[i] :
               bars + 5 - lengths[i], sunk ? ST_RED : ST_GREEN | ST_BOLD);
        x += lengths[i] + 1;
    }
}

static void draw_grid(int sx, int map[SIZE][SIZE], struct ship *f, int mine)
{
    char buf[8];
    int x, y, i, px, c;

    for (i = 0; i < SIZE; i++) {
        sprintf(buf, "%c", 'A' + i);
        st_put(sx + i * 3 + 1, GRID_Y - 1, buf, ST_WHITE);
        sprintf(buf, "%2d", i + 1);
        st_put(sx - 3, GRID_Y + i, buf, ST_WHITE);
    }
    for (y = 0; y < SIZE; y++)
        for (x = 0; x < SIZE; x++) {
            px = sx + x * 3;
            c = map[y][x];
            i = ship_at(f, x, y);
            if (i >= 0 && (mine || f[i].hits >= f[i].len || phase == OVER))
                draw_part(f, i, x, y, sx, c != HIT ? ST_GREEN | ST_BOLD :
                          f[i].hits >= f[i].len ? ST_RED :
                          ST_RED | ST_BOLD | ST_REVERSE);
            else if (c == HIT)
                st_put(px, GRID_Y + y, "###", ST_RED | ST_BOLD);
            else if (c == SPLASH)
                st_put(px, GRID_Y + y, " o ", ST_CYAN | ST_BOLD);
            else if (mine || c == CLEAR)
                st_put(px, GRID_Y + y, " . ", ST_BLUE);
            else                /* a = checkerboard */
                st_put(px, GRID_Y + y, "aaa", ST_BLUE | ST_GRAPH);
        }
}

static void draw_cursor(void)
{
    int x, y, i, ok, len;

    if (phase == PLACING && placing < SHIPS) {
        len = lengths[placing];
        ok = fits(cur_x, cur_y, down, len);
        for (i = 0; i < len; i++) {
            x = cur_x + (down ? 0 : i);
            y = cur_y + (down ? i : 0);
            if (inside(x, y))
                st_put(OWN_X + x * 3, GRID_Y + y, ok ? "###" : "XXX",
                       (ok ? ST_YELLOW : ST_RED) | ST_BOLD | ST_REVERSE);
        }
    } else if (phase == BATTLE && my_turn && !asked && burst == 0) {
        st_put(FOE_X + cur_x * 3, GRID_Y + cur_y, "[", ST_YELLOW | ST_BOLD);
        st_put(FOE_X + cur_x * 3 + 2, GRID_Y + cur_y, "]",
               ST_YELLOW | ST_BOLD);
    }
}

static void draw_all(void)
{
    static char *dots[] = { "", " .", " . .", " . . ." };
    char buf[120], *help;
    int attr;

    st_clear();
    st_put(2, 0, "F O G   F L E E T", ST_CYAN | ST_BOLD);
    sprintf(buf, "Battles won:  you %d, %s %d", wins, other, losses);
    st_put(FOE_X - 3, 0, buf, ST_WHITE);
    st_put(OWN_X, 2, "YOUR WATERS", ST_WHITE | ST_BOLD);
    sprintf(buf, "WATERS OF %s", other);
    st_put(FOE_X, 2, buf, ST_WHITE | ST_BOLD);
    draw_grid(OWN_X, own_map, own, 1);
    draw_grid(FOE_X, foe_map, foe, 0);
    draw_fleet(OWN_X, own);
    draw_fleet(FOE_X, foe);
    draw_cursor();
    if (flight > 0 || burst > 0)
        draw_shot(side ? FOE_X : OWN_X);

    attr = ST_YELLOW | ST_BOLD;
    buf[0] = 0;
    help = "";
    if (asking) {
        strcpy(buf, "  Really leave this battle?  Y / N  ");
        attr = ST_REVERSE;
    } else if (phase == PLACING && placing < SHIPS) {
        sprintf(buf, "Place your ship number %d of %d, length %d",
                placing + 1, SHIPS, lengths[placing]);
        help = "Arrows move   T turn   SPACE place   U undo   "
               "A place the rest   Q quit";
    } else if (phase == PLACING) {
        strcpy(buf, "Your fleet is ready to sail");
        help = "SPACE start   U undo   A another arrangement   Q quit";
    } else if (phase == READY) {
        sprintf(buf, "Waiting for the fleet of %s%s", other,
                dots[frames / 10 & 3]);
        help = "Q quit";
    } else if (phase == BATTLE && my_turn) {
        strcpy(buf, asked || burst > 0 ? "Fire!" : "YOUR TURN");
        help = "Arrows or a square such as C7 aim   SPACE fires   "
               "R repaint   Q quit";
    } else if (phase == BATTLE) {
        sprintf(buf, "%s is aiming%s", other, dots[frames / 10 & 3]);
        attr = ST_WHITE;
        help = "R repaint   Q quit";
    } else if (phase == OVER) {
        strcpy(buf, won ? "  VICTORY! The fog lifts, the sea is yours.  " :
               "  Your last ship is gone. The sea is lost.  ");
        attr = ST_REVERSE | ST_BOLD;
        help = again ? "Waiting for the answer   Q quit" :
               "N new battle   Q quit";
    }
    lb_middle(18, buf, attr);
    lb_middle(20, note, ST_WHITE);
    lb_middle(22, help, ST_WHITE);
}

/* ---- Course of the game ---- */

static void round_start(void)
{
    memset((char *)own, 0, sizeof(own));
    memset((char *)foe, 0, sizeof(foe));
    memset((char *)own_map, 0, sizeof(own_map));
    memset((char *)foe_map, 0, sizeof(foe_map));
    phase = PLACING;
    placing = down = 0;
    cur_x = cur_y = 3;
    foe_ready = foe_again = again = 0;
    flight = burst = asked = asking = 0;
    rounds++;
    strcpy(note, "Ships must not touch each other.");
    sid_play(3, snd_horn);
}

/* Both fleets are ready. The guest opens the first battle, after that
   the loser of the last one */
static void battle_start(void)
{
    phase = BATTLE;
    my_turn = rounds == 1 ? guest : !won;
    cur_x = cur_y = 4;
    sprintf(note, "%s the battle.", my_turn ? "You open" : "They open");
    sid_play(3, snd_horn);
    if (my_turn)
        sid_play(1, snd_turn);
}

static void set_ready(void)
{
    phase = READY;
    note[0] = 0;
    (void)pr_send("R");
    if (foe_ready)
        battle_start();
}

static void battle_end(int victory)
{
    char buf[PR_TEXT];
    int i;

    phase = OVER;
    won = victory;
    asking = 0;
    note[0] = 0;
    if (won) {
        wins++;
        sid_play(1, snd_won);
        strcpy(buf, "E");       /* show them where our ships are */
        for (i = 0; i < SHIPS; i++)
            sprintf(buf + strlen(buf), " %d%d%d", own[i].x, own[i].y,
                    own[i].down);
        (void)pr_send(buf);
    } else {
        losses++;
        sid_play(1, snd_lost);
    }
}

/* A sunk ship: everything around it must be water */
static void clear_around(struct ship *s)
{
    int x, y, ex, ey;

    ex = s->down ? s->x : s->x + s->len - 1;
    ey = s->down ? s->y + s->len - 1 : s->y;
    for (y = s->y - 1; y <= ey + 1; y++)
        for (x = s->x - 1; x <= ex + 1; x++)
            if (inside(x, y) && foe_map[y][x] == FOG)
                foe_map[y][x] = CLEAR;
}

/* The shell has arrived */
static void impact(void)
{
    burst = BURST;
    if (result == 0) {
        sid_play(2, snd_splash);
        sprintf(note, "%s: water.", square(shot_x, shot_y));
    } else {
        sid_play(2, snd_boom);
        if (result == 2)
            sid_play(3, snd_sink);
        if (side)
            sprintf(note, result == 2 ? "%s: sunk! Fire again." :
                    "%s: hit! Fire again.", square(shot_x, shot_y));
        else
            sprintf(note, result == 2 ? "%s: your ship is sinking." :
                    "%s: your ship is hit.", square(shot_x, shot_y));
    }
}

static void fire(void)
{
    char buf[20];

    if (foe_map[cur_y][cur_x] != FOG) {
        sid_play(1, snd_no);
        return;
    }
    shot_x = cur_x;
    shot_y = cur_y;
    sprintf(buf, "F %d %d", shot_x, shot_y);
    if (!pr_send(buf))
        return;
    side = 1;
    asked = 1;
    flight = FLIGHT;
    note[0] = 0;
    sid_play(1, snd_shell);
}

/* They fire at us: answer at once, show it when the shell arrives */
static void under_fire(int x, int y)
{
    char buf[40];
    int i;

    side = 0;
    shot_x = x;
    shot_y = y;
    result = 0;
    i = ship_at(own, x, y);
    if (i >= 0 && own_map[y][x] == FOG)
        result = own[i].hits + 1 >= own[i].len ? 2 : 1;
    sprintf(buf, "A %d", result);
    if (result == 2)
        sprintf(buf + 3, " %d %d %d %d %d", i, own[i].x, own[i].y,
                own[i].down, own[i].len);
    (void)pr_send(buf);
    flight = FLIGHT;
    note[0] = 0;
    sid_play(1, snd_shell);
}

/* The other side reports what our shell has done */
static void answer(int r, int i, int x, int y, int dn, int len)
{
    int ex, ey;

    asked = 0;
    result = r;
    if (r == 0) {
        foe_map[shot_y][shot_x] = SPLASH;
    } else {
        foe_map[shot_y][shot_x] = HIT;
        ex = dn ? x : x + len - 1;
        ey = dn ? y + len - 1 : y;
        if (r == 2 && i >= 0 && i < SHIPS && len == lengths[i] &&
            inside(x, y) && inside(ex, ey)) {
            put_ship(&foe[i], x, y, dn, len);
            foe[i].hits = len;
            clear_around(&foe[i]);
        }
    }
    impact();
}

static void show_rest(char *s)
{
    int i, v;

    for (i = 0; i < SHIPS && *s; i++) {
        v = atoi(s);
        if (!foe[i].there)
            put_ship(&foe[i], v / 100 % 10, v / 10 % 10, v % 10 != 0,
                     lengths[i]);
        while (*s && *s != ' ')
            s++;
        while (*s == ' ')
            s++;
    }
}

static void incoming(char *s)
{
    int n, v[6], i;

    for (i = 0; i < 6; i++)
        v[i] = -1;
    n = strlen(s) > 1 ? sscanf(s + 2, "%d %d %d %d %d %d", &v[0], &v[1],
                               &v[2], &v[3], &v[4], &v[5]) : 0;
    switch (s[0]) {
    case 'V':                   /* version and name */
        for (i = 0; i < NAME && i + 4 < (int)strlen(s); i++)
            other[i] = isprint(s[i + 4] & 127) ? s[i + 4] & 127 : '?';
        other[i] = 0;
        break;
    case 'R':
        foe_ready = 1;
        if (phase == READY)
            battle_start();
        else if (phase == PLACING)
            sprintf(note, "The fleet of %s is ready.", other);
        break;
    case 'F':
        if (phase == BATTLE && !my_turn && n >= 2 && inside(v[0], v[1]))
            under_fire(v[0], v[1]);
        break;
    case 'A':
        if (phase == BATTLE && asked && n >= 1)
            answer(v[0], v[1], v[2], v[3], v[4], v[5]);
        break;
    case 'E':
        if (phase == OVER && !won)
            show_rest(s + 2);
        break;
    case 'N':
        foe_again = 1;
        if (phase == OVER && again)
            round_start();
        else
            sprintf(note, "%s wants another battle.", other);
        break;
    }
}

/* One frame: shells fly, then the next message counts */
static void step(void)
{
    char buf[PR_TEXT];
    int i;

    frames++;
    if (flight > 0) {
        if (--flight == 0 && side == 0) {
            i = ship_at(own, shot_x, shot_y);
            if (result != 0) {
                own_map[shot_y][shot_x] = HIT;
                own[i].hits++;
            } else if (own_map[shot_y][shot_x] == FOG) {
                own_map[shot_y][shot_x] = SPLASH;
            }
            impact();
        }
        return;
    }
    if (burst > 0) {
        if (--burst > 0)
            return;
        if (all_sunk(side ? foe : own)) {
            battle_end(side);
        } else if (result == 0) {
            my_turn = !my_turn;
            if (my_turn)
                sid_play(1, snd_turn);
        }
        return;
    }
    while (flight == 0 && burst == 0 && pr_recv(buf))
        incoming(buf);
}

/* ---- Keys ---- */

static void place_key(int c)
{
    if (c == 't' || c == 'T') {
        down = !down;
    } else if (c == 'a' || c == 'A') {
        if (placing == SHIPS) {
            memset((char *)own, 0, sizeof(own));
            placing = 0;
        }
        put_rest();
        sid_play(1, snd_set);
    } else if (c == 'u' || c == 'U' || c == 127 || c == 8) {
        if (placing > 0)
            own[--placing].there = 0;
    } else if (c == ' ' || c == 13) {
        if (placing == SHIPS) {
            set_ready();
        } else if (fits(cur_x, cur_y, down, lengths[placing])) {
            put_ship(&own[placing], cur_x, cur_y, down, lengths[placing]);
            placing++;
            sid_play(1, snd_set);
        } else {
            sid_play(1, snd_no);
        }
    }
}

static void aim_key(int c)
{
    if (c >= 'a' && c <= 'j')
        cur_x = c - 'a';
    else if (c >= 'A' && c <= 'J')
        cur_x = c - 'A';
    else if (c >= '0' && c <= '9')
        cur_y = c == '0' ? 9 : c - '1';     /* 0 is row 10 */
    else if ((c == ' ' || c == 13) && !asked && flight == 0 && burst == 0)
        fire();
}

static void game_key(int c)
{
    if (asking) {
        if (c == 'y' || c == 'Y' || c == 'j' || c == 'J')
            leave = 1;
        else
            asking = 0;
        return;
    }
    if (c == 'q' || c == 'Q') {
        if (phase == OVER)
            leave = 1;
        else
            asking = 1;
    } else if (c == 'r' || c == 'R') {
        st_redraw();
    } else if (c == ST_UP || c == ST_DOWN || c == ST_LEFT ||
               c == ST_RIGHT) {
        cur_x += (c == ST_RIGHT) - (c == ST_LEFT);
        cur_y += (c == ST_DOWN) - (c == ST_UP);
        if (cur_x < 0 || cur_x >= SIZE)
            cur_x = cur_x < 0 ? 0 : SIZE - 1;
        if (cur_y < 0 || cur_y >= SIZE)
            cur_y = cur_y < 0 ? 0 : SIZE - 1;
    } else if (phase == PLACING) {
        place_key(c);
    } else if (phase == BATTLE && my_turn) {
        aim_key(c);
    } else if (phase == OVER && (c == 'n' || c == 'N') && !again) {
        again = 1;
        (void)pr_send("N");
        if (foe_again)
            round_start();
    }
}

/* ---- From the connection to its end ---- */

static void play(int opened)
{
    char buf[40];
    int c;

    guest = !opened;
    rounds = wins = losses = won = 0;
    strcpy(other, "THE OTHER");
    sprintf(buf, "V 1 %s", me);
    (void)pr_send(buf);
    sound_setup();
    round_start();
    while (!leave && !st_break()) {
        while ((c = st_key()) != ST_NOKEY && !leave)
            game_key(c);
        step();
        if (pr_state() != PR_LINKED)
            break;
        draw_all();
        st_show();
        st_frame(FRAME);
    }
    if (leave || st_break())
        return;
    sprintf(note, "%s has left.", other);
    asking = 0;
    draw_all();
    lb_middle(18, "      THE OTHER FLEET HAS LEFT - PRESS SPACE      ",
           ST_REVERSE);
    lb_middle(20, "                                                  ", 0);
    lb_middle(22, "                                                  "
           "                    ", 0);
    st_show();
    while ((c = st_key()) != ' ' && c != 'q' && c != 'Q' && !st_break())
        st_frame(FRAME);
}

/* ---- Start ---- */

static void draw_title(int tick)
{
    static char *ship[] = {
        "        |    |        ",
        "      __|____|__      ",
        "  ___|__o__o__o_|____ ",
        "  \\                 / ",
        "   \\_______________/  " };
    int i, x, y;

    st_clear();
    lb_middle(1, "F O G   F L E E T", ST_CYAN | ST_BOLD);
    lb_middle(2, "Two fleets search for each other in the fog", ST_WHITE);
    for (i = 0; i < 5; i++)
        st_put(29, 4 + i, ship[i], ST_WHITE | ST_BOLD);
    /* Banks of fog drift past */
    for (y = 0; y < 5; y++)
        for (i = 0; i < 4; i++) {
            x = (i * 23 + y * 13 + tick / 10 * (y & 1 ? 1 : 2)) % 92 - 12;
            st_put(x, 4 + y, "aaaaaaaaaaa", ST_BLUE | ST_GRAPH);
        }
}

int main(void)
{
    int opened;

    if (lb_start(PR_FOGFLEET, "FOGFLEET") == ST_NOTERM)
        return 1;
    strcpy(me, lb_name());
    while (!leave && lb_run(draw_title, &opened)) {
        /* Both players may have started in the same moment */
        seed = (st_ms() + atoi(pr_where()) * 7919L) % 53125L;
        play(opened);
        pr_close();
        sid_quiet();
    }
    pr_close();
    st_close();
    return 1;                   /* 1 means success on VMS */
}
$$END$$
$ WRITE SYS$OUTPUT "PEARLS.C"
$ CREATE PEARLS.C
$ DECK/DOLLARS="$$END$$"
/*
 * PEARLS.C - Sinking Pearls: two divers drop pearls between the kelp.
 * Whoever gets four of them in a row wins. For two players at two
 * terminals, uses SIDLIB, PAIRLIB and LOBBY.
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include "sidlib.h"
#include "pairlib.h"
#include "lobby.h"

#define FRAME   50              /* ms */
#define COLS    7
#define ROWS    6
#define WIDE    6               /* screen columns per lane */
#define LEFT    4               /* screen column of the first lane */
#define TOP     5               /* screen line of the highest pearl */
#define BED     (TOP + 2 * ROWS)        /* line of the sea bed */
#define SIDE    52              /* screen column of the text */

/* Phases */
#define PLAYING 1
#define OVER    2

#define EMPTY   0
#define MINE    1
#define THEIRS  2

static int lane[COLS][ROWS];    /* row 0 lies on the sea bed */
static int win_x[4], win_y[4];
static int phase, my_turn, cur, frames, dropped;
static int fall_x, fall_y, fall_to, fall_who;   /* fall_who 0 = none */
static int white;               /* 1 = we have the white pearls */
static int guest, starter, again, foe_again, asking;
static int wins, losses, draws, result;
static char other[LB_NAME + 1], note[81];
static int leave = 0;

/* ---- Sounds ---- */

static struct sid_step snd_fall[] = {
    { 600, 880, 330, SID_TRIANGLE }, { 0, 0, 0, 0 } };
static struct sid_step snd_plop[] = {
    { 40, 180, 520, SID_TRIANGLE }, { 50, 520, 240, SID_TRIANGLE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_sand[] = {
    { 70, 900, 300, SID_NOISE }, { 0, 0, 0, 0 } };
static struct sid_step snd_turn[] = {
    { 80, 1175, 0, SID_TRIANGLE }, { 140, 1568, 0, SID_TRIANGLE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_no[] = {
    { 110, 98, 0, SID_PULSE }, { 0, 0, 0, 0 } };
static struct sid_step snd_start[] = {
    { 120, 523, 0, SID_TRIANGLE }, { 120, 784, 0, SID_TRIANGLE },
    { 120, 659, 0, SID_TRIANGLE }, { 300, 988, 0, SID_TRIANGLE },
    { 0, 0, 0, 0 } };
/* One bell for each of the four pearls */
static struct sid_step snd_won[] = {
    { 200, 659, 0, SID_TRIANGLE }, { 200, 784, 0, SID_TRIANGLE },
    { 200, 988, 0, SID_TRIANGLE }, { 700, 1319, 0, SID_TRIANGLE },
    { 0, 0, 0, 0 } };
static struct sid_step snd_lost[] = {
    { 200, 494, 0, SID_TRIANGLE }, { 200, 440, 0, SID_TRIANGLE },
    { 200, 370, 0, SID_TRIANGLE }, { 700, 247, 185, SID_TRIANGLE },
    { 0, 0, 0, 0 } };

/* Voice 1: signals, voice 2: falling pearl, voice 3: landing */
static void sound_setup(void)
{
    sid_quiet();
    sid_volume(13);
    sid_pulse(1, 1800);
    sid_env(1, 0, 9, 4, 9);
    sid_env(2, 2, 5, 7, 6);
    sid_env(3, 0, 7, 6, 7);
}

/* ---- Rules ---- */

/* Free row of a lane, ROWS = full */
static int free_row(int x)
{
    int y;

    for (y = 0; y < ROWS && lane[x][y] != EMPTY; y++)
        ;
    return y;
}

/* Four in a row through x, y? Remembers them for the screen */
static int four(int x, int y)
{
    static int dx[] = { 1, 0, 1, 1 }, dy[] = { 0, 1, 1, -1 };
    int d, n, i, j, who;

    who = lane[x][y];
    for (d = 0; d < 4; d++) {
        i = x;
        j = y;
        while (i >= 0 && i < COLS && j >= 0 && j < ROWS &&
               lane[i][j] == who) {
            i -= dx[d];
            j -= dy[d];
        }
        for (n = 0; n < 4; n++) {
            i += dx[d];
            j += dy[d];
            if (i >= COLS || j >= ROWS || j < 0 || lane[i][j] != who)
                break;
            win_x[n] = i;
            win_y[n] = j;
        }
        if (n == 4)
            return 1;
    }
    return 0;
}

/* ---- Drawing ---- */

static void draw_pearl(int x, int y, int is_white, int blink)
{
    int attr;

    attr = is_white ? ST_WHITE | ST_BOLD : ST_MAGENTA | ST_BOLD;
    if (blink && frames / 6 % 2)
        attr |= ST_REVERSE;
    st_put(x, y, is_white ? "/~~\\" : "/##\\", attr);
    st_put(x, y + 1, is_white ? "\\__/" : "\\##/", attr);
}

static void draw_sea(void)
{
    static char *weed[] = { ")", "(" };
    int x, y;

    for (x = 0; x <= COLS; x++)
        for (y = TOP; y < BED; y++)
            st_put(LEFT + x * WIDE, y, weed[(y + x + frames / 20) & 1],
                   ST_GREEN);
    /* a = checkerboard */
    for (x = 0; x <= COLS * WIDE; x++)
        st_put(LEFT + x, BED, "a", ST_YELLOW | ST_GRAPH);
}

static void draw_all(void)
{
    static char *dots[] = { "", " .", " . .", " . . ." };
    char buf[120], *help;
    int x, y, i, n, attr;

    st_clear();
    st_put(2, 0, "S I N K I N G   P E A R L S", ST_CYAN | ST_BOLD);
    draw_sea();
    for (x = 0; x < COLS; x++) {
        sprintf(buf, "%d", x + 1);
        st_put(LEFT + 3 + x * WIDE, BED + 1, buf,
               x == cur ? ST_WHITE | ST_BOLD : ST_WHITE);
        for (y = 0; y < ROWS; y++) {
            if (lane[x][y] == EMPTY)
                continue;
            n = 0;
            for (i = 0; i < 4; i++)
                n |= phase == OVER && result != 0 && win_x[i] == x &&
                     win_y[i] == y;
            draw_pearl(LEFT + 1 + x * WIDE, BED - 2 - 2 * y,
                       (lane[x][y] == MINE) == white, n);
        }
    }
    if (fall_who)
        draw_pearl(LEFT + 1 + fall_x * WIDE, fall_y,
                   (fall_who == MINE) == white, 0);
    else if (phase == PLAYING && my_turn && !dropped)
        draw_pearl(LEFT + 1 + cur * WIDE, TOP - 3, white, 0);

    draw_pearl(SIDE, 4, white, 0);
    st_put(SIDE + 6, 4, "You", ST_WHITE | ST_BOLD);
    sprintf(buf, "won %d", wins);
    st_put(SIDE + 6, 5, buf, ST_WHITE);
    draw_pearl(SIDE, 8, !white, 0);
    st_put(SIDE + 6, 8, other, ST_WHITE | ST_BOLD);
    sprintf(buf, "won %d", losses);
    st_put(SIDE + 6, 9, buf, ST_WHITE);
    sprintf(buf, "Draws %d", draws);
    st_put(SIDE + 6, 12, buf, ST_WHITE);

    attr = ST_YELLOW | ST_BOLD;
    help = "R repaint   Q quit";
    if (asking) {
        strcpy(buf, "  Really leave this game?  Y / N  ");
        attr = ST_REVERSE;
        help = "";
    } else if (phase == OVER) {
        strcpy(buf, result > 0 ? "  FOUR IN A ROW - YOU WIN!  " :
               result < 0 ? "  Four in a row for the other side.  " :
               "  The sea is full. A draw.  ");
        attr = ST_REVERSE | ST_BOLD;
        help = again ? "Waiting for the answer   Q quit" :
               "N new game   Q quit";
    } else if (my_turn) {
        strcpy(buf, fall_who || dropped ? "Sinking ..." : "YOUR TURN");
        help = "Left/right or 1-7 choose a lane   SPACE drops the pearl   "
               "R repaint   Q quit";
    } else {
        sprintf(buf, "%s is thinking%s", other, dots[frames / 10 & 3]);
        attr = ST_WHITE;
    }
    lb_middle(20, buf, attr);
    lb_middle(21, note, ST_WHITE);
    lb_middle(23, help, ST_WHITE);
}

/* ---- Course of the game ---- */

static void game_start(void)
{
    memset((char *)lane, 0, sizeof(lane));
    phase = PLAYING;
    fall_who = dropped = asking = again = foe_again = 0;
    cur = COLS / 2;
    my_turn = starter;
    note[0] = 0;
    sid_play(1, snd_start);
}

static void pearl_drops(int x, int who)
{
    fall_x = x;
    fall_y = TOP - 3;
    fall_to = BED - 2 - 2 * free_row(x);
    fall_who = who;
    sid_play(2, snd_fall);
}

static void game_over(int r)
{
    phase = OVER;
    asking = 0;
    result = r;
    wins += r > 0;
    losses += r < 0;
    draws += r == 0;
    if (r != 0)
        starter = r < 0;        /* the loser begins the next game */
    else
        starter = !starter;
    sid_play(1, r > 0 ? snd_won : snd_lost);
}

static void landed(void)
{
    int x, y, who, i;

    x = fall_x;
    y = free_row(x);
    who = fall_who;
    lane[x][y] = who;
    fall_who = dropped = 0;
    sid_off(2);
    sid_play(3, y == 0 ? snd_sand : snd_plop);
    if (four(x, y)) {
        game_over(who == MINE ? 1 : -1);
        return;
    }
    for (i = 0; i < COLS && free_row(i) == ROWS; i++)
        ;
    if (i == COLS) {
        game_over(0);
        return;
    }
    my_turn = who != MINE;
    if (my_turn)
        sid_play(1, snd_turn);
}

static void incoming(char *s)
{
    int i, x;

    switch (s[0]) {
    case 'V':                   /* version and name */
        for (i = 0; i < LB_NAME && i + 4 < (int)strlen(s); i++)
            other[i] = isprint(s[i + 4] & 127) ? s[i + 4] & 127 : '?';
        other[i] = 0;
        break;
    case 'P':
        x = strlen(s) > 2 ? s[2] - '0' : -1;
        if (phase == PLAYING && !my_turn && x >= 0 && x < COLS &&
            free_row(x) < ROWS)
            pearl_drops(x, THEIRS);
        break;
    case 'N':
        foe_again = 1;
        if (phase == OVER && again)
            game_start();
        else
            sprintf(note, "%s wants another game.", other);
        break;
    }
}

static void step(void)
{
    char buf[PR_TEXT];

    frames++;
    if (fall_who) {
        if (fall_y < fall_to)
            fall_y++;
        else
            landed();
        return;
    }
    while (!fall_who && pr_recv(buf))
        incoming(buf);
}

static void drop(void)
{
    char buf[20];

    if (free_row(cur) == ROWS) {
        sid_play(1, snd_no);
        strcpy(note, "This lane is full.");
        return;
    }
    sprintf(buf, "P %d", cur);
    if (!pr_send(buf))
        return;
    note[0] = 0;
    dropped = 1;
    pearl_drops(cur, MINE);
}

static void game_key(int c)
{
    if (asking) {
        if (c == 'y' || c == 'Y' || c == 'j' || c == 'J')
            leave = 1;
        else
            asking = 0;
    } else if (c == 'q' || c == 'Q') {
        if (phase == OVER)
            leave = 1;
        else
            asking = 1;
    } else if (c == 'r' || c == 'R') {
        st_redraw();
    } else if (c == ST_LEFT) {
        cur -= cur > 0;
    } else if (c == ST_RIGHT) {
        cur += cur < COLS - 1;
    } else if (c >= '1' && c < '1' + COLS) {
        cur = c - '1';
    } else if (c == ' ' || c == 13 || c == ST_DOWN) {
        if (phase == PLAYING && my_turn && !fall_who)
            drop();
    } else if ((c == 'n' || c == 'N') && phase == OVER && !again) {
        again = 1;
        (void)pr_send("N");
        if (foe_again)
            game_start();
    }
}

static void play(int opened)
{
    char buf[40];
    int c;

    guest = !opened;
    white = guest;              /* white begins the first game */
    starter = guest;
    wins = losses = draws = 0;
    strcpy(other, "THE OTHER");
    sprintf(buf, "V 1 %s", lb_name());
    (void)pr_send(buf);
    sound_setup();
    game_start();
    while (!leave && !st_break()) {
        while ((c = st_key()) != ST_NOKEY && !leave)
            game_key(c);
        step();
        if (pr_state() != PR_LINKED)
            break;
        draw_all();
        st_show();
        st_frame(FRAME);
    }
    if (leave || st_break())
        return;
    draw_all();
    for (c = 20; c < 24; c++)
        lb_middle(c, "                                                  "
                  "                            ", 0);
    lb_middle(20, "  THE OTHER DIVER HAS LEFT - PRESS SPACE  ", ST_REVERSE);
    st_show();
    while ((c = st_key()) != ' ' && c != 'q' && c != 'Q' && !st_break())
        st_frame(FRAME);
}

/* ---- Start ---- */

static void draw_title(int tick)
{
    static int px[] = { 8, 17, 58, 67 };
    int i, y;

    st_clear();
    lb_middle(2, "S I N K I N G   P E A R L S", ST_CYAN | ST_BOLD);
    lb_middle(4, "Two divers, four pearls in a row", ST_WHITE);
    lb_middle(5, "across, down or diagonal", ST_WHITE);
    frames = 0;
    for (i = 0; i < 4; i++) {
        y = (tick / 4 + i * 5) % 12;
        draw_pearl(px[i], y > 6 ? 6 : y, i & 1, 0);
    }
    for (i = 0; i < ST_COLS; i++)
        st_put(i, 8, "a", ST_YELLOW | ST_GRAPH);
}

int main(void)
{
    int opened;

    if (lb_start(PR_PEARLS, "PEARLS") == ST_NOTERM)
        return 1;
    while (!leave && lb_run(draw_title, &opened)) {
        play(opened);
        pr_close();
        sid_quiet();
    }
    pr_close();
    st_close();
    return 1;                   /* 1 means success on VMS */
}
$$END$$
$ WRITE SYS$OUTPUT "PAIRNET.C"
$ CREATE PAIRNET.C
$ DECK/DOLLARS="$$END$$"
/*
 * PAIRNET.C - lets players on other nodes join the open games of this one
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 *
 * DECnet starts this program when somebody connects to TASK=PAIRNET. It
 * passes messages between the network and the game, see PAIRLIB.C.
 *   from the guest:  I number of the kind of game    J game to join
 *   to the guest:    G game, user    E end of the list
 *                    Y accepted      N refused
 *   both ways:       D text          B bye
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "netlink.h"
#include "pairlib.h"
#include "sidlib.h"

#define PAUSE 40                /* ms between two looks */
#define IDLE_SECS 900           /* a guest who only looks at the list */

static void send_list(void)
{
    struct pr_game list[9];
    char buf[LN_MAX];
    int i, n;

    n = pr_list(list, 9);
    for (i = 0; i < n; i++) {
        sprintf(buf, "G%.31s %.31s", list[i].where, list[i].who);
        (void)ln_send(buf);
        if (i % 4 == 3)
            st_frame(PAUSE);    /* do not send too much at once */
    }
    (void)ln_send("E");
}

int main(void)
{
    char buf[LN_MAX], text[PR_TEXT];
    time_t start, next;
    int game, linked;

    if (!ln_accept())
        return 1;
    game = linked = 0;
    start = time(NULL);
    next = 0;
    while (ln_up()) {
        while (ln_recv(buf)) {
            if (buf[0] == 'I' && game == 0) {
                game = atoi(buf + 1);
                if (game < 1 || game > 50)
                    return 1;
                pr_init(game);
            } else if (buf[0] == 'J' && game && pr_state() == PR_NONE) {
                if (!pr_join(buf + 1))
                    game = -1;
            } else if (buf[0] == 'D' && linked) {
                (void)pr_send(buf + 1);
            } else if (buf[0] == 'B') {
                pr_close();
                return 1;
            }
        }
        if (game > 0 && pr_state() == PR_NONE) {
            if (time(NULL) >= next) {
                send_list();
                next = time(NULL) + 2;
            }
            if (time(NULL) - start > IDLE_SECS)
                break;
        }
        while (pr_recv(text)) {
            sprintf(buf, "D%s", text);
            (void)ln_send(buf);
        }
        if (!linked && pr_state() == PR_LINKED) {
            linked = 1;
            (void)ln_send("Y");
        }
        if (game < 0 || pr_state() == PR_LOST) {
            (void)ln_send(linked ? "B" : "N");
            /* The guest hangs up when it has read this */
            for (game = 0; game < 100 && ln_up(); game++) {
                (void)ln_recv(buf);
                st_frame(PAUSE);
            }
            break;
        }
        st_frame(PAUSE);
    }
    pr_close();
    ln_close();
    return 1;
}
$$END$$
$ WRITE SYS$OUTPUT "ORGAN.C"
$ CREATE ORGAN.C
$ DECK/DOLLARS="$$END$$"
/*
 * ORGAN.C - the smallest SIDLIB example: the keyboard as an organ
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#include <stdio.h>
#include <string.h>
#include "sidlib.h"

static struct sid_step hello[] = {
    { 120, 262, 0, SID_PULSE },
    { 120, 330, 0, SID_PULSE },
    { 120, 392, 0, SID_PULSE },
    { 300, 523, 0, SID_PULSE },
    { 0, 0, 0, 0 }
};

int main(void)
{
    static char keys[] = "ASDFGHJK";
    static int hz[] = { 262, 294, 330, 349, 392, 440, 494, 523 };
    char *p;
    int c;

    c = st_open();
    if (c == ST_NOTERM) {
        printf("ORGAN needs a terminal.\n");
        return 1;
    }
    st_put(5, 3, "SIDLIB - Organ", ST_BOLD | ST_YELLOW);
    st_put(5, 5, "A S D F G H J K  play, space = silence, Q = quit", 0);
    if (c != ST_SOUND)
        st_put(5, 7, "This terminal is not SIDTERM, so it stays silent.", 0);
    st_show();

    sid_volume(12);
    sid_pulse(1, 1024);
    sid_env(1, 1, 9, 6, 9);
    sid_play(1, hello);

    for (;;) {
        st_frame(30);
        c = st_key();
        if (st_break() || c == 'q' || c == 'Q')
            break;
        if (c == ' ')
            sid_off(1);
        if (c >= 'a' && c <= 'z')
            c -= 32;
        p = c > 32 && c < 127 ? strchr(keys, c) : NULL;
        if (p != NULL)
            sid_on(1, hz[p - keys], SID_PULSE);
    }
    st_close();
    return 1;                   /* 1 means success on VMS */
}
$$END$$
$ WRITE SYS$OUTPUT "SIDVAXC.OPT"
$ CREATE SIDVAXC.OPT
$ DECK/DOLLARS="$$END$$"
SYS$SHARE:VAXCRTL.EXE/SHARE
$$END$$
$ WRITE SYS$OUTPUT "SIDDECC.OPT"
$ CREATE SIDDECC.OPT
$ DECK/DOLLARS="$$END$$"
SYS$SHARE:DECC$SHR.EXE/SHARE
$$END$$
$ WRITE SYS$OUTPUT "SIDBUILD.COM"
$ CREATE SIDBUILD.COM
$ DECK/DOLLARS="$$END$$"
$! SIDBUILD.COM - build SIDLIB.OLB, JELLYFISH.EXE, FOGFLEET.EXE ...
$!
$!   @SIDBUILD         finds the compiler itself
$!   @SIDBUILD VAXC    uses VAX C
$!   @SIDBUILD DECC    uses DEC C
$!
$ OLD_DIR = F$ENVIRONMENT("DEFAULT")
$ ON WARNING THEN GOTO FAILED
$ ON CONTROL_Y THEN GOTO FAILED
$ PROC = F$ENVIRONMENT("PROCEDURE")
$ PROC_DEV = F$PARSE(PROC,,,"DEVICE")
$ PROC_DIR = F$PARSE(PROC,,,"DIRECTORY")
$ SET DEFAULT 'PROC_DEV''PROC_DIR'
$ COMPILER = F$EDIT(P1,"UPCASE,TRIM")
$ HAVE_DECC = 0
$ HAVE_VAXC = 0
$ IF F$SEARCH("SYS$SYSTEM:DECC$COMPILER.EXE") .NES. "" THEN HAVE_DECC = 1
$ IF F$SEARCH("SYS$SYSTEM:VAXC.EXE") .NES. "" THEN HAVE_VAXC = 1
$ IF COMPILER .NES. "" THEN GOTO CHOSEN
$ IF HAVE_VAXC THEN COMPILER = "VAXC"
$ IF HAVE_DECC THEN COMPILER = "DECC"
$ IF COMPILER .EQS. "" THEN GOTO NO_CC
$CHOSEN:
$ CCCMD = "CC"
$ IF COMPILER .EQS. "DECC" THEN CCCMD = "CC/DECC/PREFIX=ALL"
$ IF COMPILER .EQS. "VAXC" .AND. HAVE_DECC THEN CCCMD = "CC/VAXC"
$ RTL = ""
$ SECOND = ""
$ IF COMPILER .EQS. "VAXC" THEN RTL = ",SIDVAXC.OPT/OPTIONS"
$ IF F$GETSYI("HW_MODEL") .GE. 1024 THEN GOTO AXP
$ IF COMPILER .EQS. "DECC" THEN SECOND = ",SIDDECC.OPT/OPTIONS"
$ GOTO COMPILE
$!
$AXP:
$ CCCMD = "CC/STANDARD=RELAXED_ANSI89/PREFIX=ALL"
$ RTL = ""
$!
$COMPILE:
$ WRITE SYS$OUTPUT "Compiler: ",CCCMD
$! Compiler messages and warnings do not stop the build
$ ON ERROR THEN GOTO FAILED
$ WRITE SYS$OUTPUT "  SIDLIB.C"
$ 'CCCMD' SIDLIB.C
$ WRITE SYS$OUTPUT "  PAIRLIB.C"
$ 'CCCMD' PAIRLIB.C
$ WRITE SYS$OUTPUT "  NETLINK.C"
$ 'CCCMD' NETLINK.C
$ WRITE SYS$OUTPUT "  LOBBY.C"
$ 'CCCMD' LOBBY.C
$ LIBRARY/CREATE/OBJECT SIDLIB.OLB -
    SIDLIB.OBJ,PAIRLIB.OBJ,NETLINK.OBJ,LOBBY.OBJ
$ I = 0
$NEXT:
$ M = F$ELEMENT(I,",","JELLYFISH,FOGFLEET,PEARLS,PAIRNET,ORGAN")
$ IF M .EQS. "," THEN GOTO FINISHED
$ WRITE SYS$OUTPUT "  ",M,".C"
$ 'CCCMD' 'M'.C
$ SET NOON
$ LINK/EXECUTABLE='M'.EXE 'M',SIDLIB/LIBRARY'RTL'
$ RESULT = $STATUS
$ IF RESULT THEN GOTO LINKED
$ IF SECOND .EQS. "" THEN GOTO FAILED
$! DECC$SHR may be missing in IMAGELIB, then name it explicitly
$ WRITE SYS$OUTPUT "Second attempt with DECC$SHR ..."
$ LINK/EXECUTABLE='M'.EXE 'M',SIDLIB/LIBRARY'SECOND'
$ RESULT = $STATUS
$ IF .NOT. RESULT THEN GOTO FAILED
$ RTL = SECOND
$LINKED:
$ ON ERROR THEN GOTO FAILED
$ I = I + 1
$ GOTO NEXT
$!
$FINISHED:
$! For players on other nodes, see SIDLIB.TXT
$ OPEN/WRITE SID_OUT PAIRNET.COM
$ WRITE SID_OUT "$ RUN ",PROC_DEV,PROC_DIR,"PAIRNET.EXE"
$ CLOSE SID_OUT
$ WRITE SYS$OUTPUT "Done. To play: RUN JELLYFISH, FOGFLEET or PEARLS"
$ SET DEFAULT 'OLD_DIR'
$ EXIT 1
$!
$NO_CC:
$ WRITE SYS$OUTPUT "No C compiler found (DEC C or VAX C)."
$!
$FAILED:
$ SET NOON
$ WRITE SYS$OUTPUT "SIDBUILD aborted."
$ SET DEFAULT 'OLD_DIR'
$ EXIT 44
$$END$$
$ SET NOON
$ @SIDBUILD 'P1'
$ EXIT
