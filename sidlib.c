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
