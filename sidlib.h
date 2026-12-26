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
