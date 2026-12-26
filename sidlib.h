/*
 * SIDLIB.H - Bildschirm, Tasten und SID-Ton fuer C-Programme an SIDTERM
 *
 * Copyright (c) 2026 Humpelschnurz, MIT-Lizenz, siehe SIDLIB.TXT
 */
#ifndef SIDLIB_H
#define SIDLIB_H

/* ---- Bildschirm: 80 x 24, x = 0 bis 79, y = 0 bis 23 ---- */

#define ST_COLS 80
#define ST_ROWS 24

/* Farben (nur Terminals mit Farbe) und Attribute, mit | verbinden */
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
#define ST_GRAPH    128         /* Grafikzeichen des VT100, "q" = Strich */

/* Ergebnis von st_open */
#define ST_NOTERM   0           /* kein Terminal, nichts wird ausgegeben */
#define ST_SILENT   1           /* Terminal ohne Ton */
#define ST_SOUND    2           /* SIDTERM, der Ton laeuft */

int  st_open(void);
void st_close(void);            /* geschieht beim Programmende von selbst */
int  st_break(void);            /* 1 = CTRL/C wurde gedrueckt */

void st_clear(void);
void st_put(int x, int y, char *text, int attr);
void st_show(void);             /* erst das zeigt die Aenderungen */
void st_redraw(void);           /* das naechste st_show malt alles neu */

/* ---- Tasten ---- */

#define ST_NOKEY    (-1)
#define ST_UP       256
#define ST_DOWN     257
#define ST_RIGHT    258
#define ST_LEFT     259

int  st_key(void);              /* wartet nie */

/* ---- Zeit ---- */

long st_ms(void);               /* seit st_open, in Schritten von 10 */
void st_frame(int ms);          /* wartet auf den naechsten Takt */

/* ---- SID: Stimmen 1 bis 3 ---- */

#define SID_TRIANGLE 16
#define SID_SAWTOOTH 32
#define SID_PULSE    64
#define SID_NOISE    128

#define SID_LOWPASS  16
#define SID_BANDPASS 32
#define SID_HIGHPASS 64

/* Ein Schritt einer Tonfolge: ms lang von hz nach hz2 gleiten.
   hz = 0 ist eine Pause, ms = 0 beendet die Folge. */
struct sid_step {
    int ms;
    int hz;
    int hz2;
    int wave;
};

void sid_poke(int reg, int value);      /* Register 0 bis 24 */
void sid_volume(int volume);            /* 0 bis 15 */
void sid_env(int voice, int attack, int decay, int sustain, int release);
void sid_pulse(int voice, int width);   /* 0 bis 4095, 2048 = Rechteck */
void sid_filter(int cutoff, int resonance, int voices, int mode);
void sid_on(int voice, int hz, int wave);
void sid_off(int voice);
void sid_play(int voice, struct sid_step *steps);  /* laeuft nebenher */
int  sid_busy(int voice);
void sid_quiet(void);                   /* alles aus, Register auf 0 */
void sid_flush(void);                   /* sofort abschicken */

#endif
