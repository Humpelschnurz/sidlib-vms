$! SIDLIB_2.COM - C library for SIDTERM, and Jellyfish Alarm
$! Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
$!   @SIDLIB_2 [VAXC|DECC]
$ ON WARNING THEN GOTO INST_ABORT
$ L_WANT = 001870
$ C_WANT = 051453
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
SIDLIB 2 - screen, keys and SID sound for C programs running in SIDTERM
======================================================================
Deutsche Anleitung: LIESMICH.TXT

INSTALLING
  $ @SIDLIB_2               checks the file, creates the sources, builds
  $ RUN JELLYFISH           the game Jellyfish Alarm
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
SIDLIB 2 - Bildschirm, Tasten und SID-Ton fuer C-Programme an SIDTERM
====================================================================
English manual: SIDLIB.TXT

INSTALLIEREN
  $ @SIDLIB_2               prueft die Datei, legt die Quellen an, baut
  $ RUN JELLYFISH           das Spiel Jellyfish Alarm (Quallenalarm)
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
$! SIDBUILD.COM - build SIDLIB.OLB, JELLYFISH.EXE and ORGAN.EXE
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
$ LIBRARY/CREATE/OBJECT SIDLIB.OLB SIDLIB.OBJ
$ I = 0
$NEXT:
$ M = F$ELEMENT(I,",","JELLYFISH,ORGAN")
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
$ WRITE SYS$OUTPUT "Done. To play: RUN JELLYFISH"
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
