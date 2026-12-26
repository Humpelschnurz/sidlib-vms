/*
 * QUALLEN.C - Quallenalarm: Weltraumquallen treiben auf das Riff zu.
 * Ein Spiel fuer SIDTERM mit SIDLIB.
 *
 * Copyright (c) 2026 Humpelschnurz, MIT-Lizenz, siehe SIDLIB.TXT
 */
#include <stdio.h>
#include <string.h>
#include "sidlib.h"

#define FRAME      50           /* ms, also 20 Bilder je Sekunde */
#define FINE       256          /* so viele Teile hat eine Zeile */
#define TOP        1            /* erste Zeile des Spielfelds */
#define REEF       23           /* Zeile des Riffs */
#define BOAT_Y     21
#define BOAT_W     7
#define BOATS      3
#define EXTRA_BOAT 2500         /* alle so viele Punkte ein Boot dazu */

#define MAX_JELLY  24
#define MAX_LARVA  8
#define MAX_SHOT   6
#define MAX_STING  8
#define MAX_PUFF   10

/* Arten */
#define MOON       0            /* Mondqualle */
#define FIRE       1            /* Feuerqualle, zerfaellt in zwei Larven */
#define GLASS      2            /* Glasqualle, meist kaum zu sehen */

struct jelly { int alive, kind, group, place, x, y; };
struct thing { int alive, x, y, dx, age; };

static struct jelly jelly[MAX_JELLY];
static struct thing larva[MAX_LARVA], shot[MAX_SHOT], sting[MAX_STING];
static struct thing puff[MAX_PUFF], bottle;

static int jellies, wave, boats, boat_x, boat_dir, twin, pulse, tick;
static int base, wave_size;
static long score, record = 0, next_boat;
static int sound;
static int leave = 0;           /* 1 = Q wurde gedrueckt */

/* ---- Toene ---- */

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

/* Stimme 1: Boot, Stimme 2: Treffer, Stimme 3: Quallen */
static void sound_setup(void)
{
    sid_quiet();
    sid_volume(13);
    sid_pulse(1, 1400);
    sid_env(1, 0, 6, 7, 5);
    sid_env(2, 0, 7, 8, 8);
    sid_env(3, 1, 6, 9, 5);
}

/* ---- Hilfen ---- */

static long seed = 4711;

static int dice(int n)          /* 0 bis n-1 */
{
    seed = (seed * 171L + 11213L) % 53125L;
    return (int)(seed * n / 53125L);
}

/* Sinus: 64 Schritte im Kreis, Ergebnis -64 bis 64 */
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

/* Rundet auch bei negativen Zahlen auf jeder Maschine gleich */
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

/* ---- Wellen ---- */

/* Drei Formationen im Wechsel: Ketten, Ringe, Vorhaenge */
static void jelly_place(struct jelly *j)
{
    int row, g, p;

    row = base / FINE;
    g = j->group;
    p = j->place;
    switch (wave % 3) {
    case 1:                     /* Ketten, schlaengeln gegeneinander */
        j->x = 9 + p * 9 + scaled(wobble(tick / 2 + g * 32), 8);
        j->y = row + g * 5 + 1 + scaled(wobble(tick + p * 9), 1);
        break;
    case 2:                     /* Ringe, drehen sich */
        j->x = 12 + g * 25 + scaled(wobble(tick / 3), 3) +
               scaled(wobble((g & 1 ? -tick : tick) + p * 64 / 6 + 16), 9);
        j->y = row + 4 + scaled(wobble((g & 1 ? -tick : tick) +
                                       p * 64 / 6), 4);
        break;
    default:                    /* Vorhaenge, schwingen unten weiter */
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

/* ---- Zeichnen ---- */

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

    /* a = Karomuster, q = Strich */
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
    sprintf(buf, "PUNKTE %05ld   REKORD %05ld   WELLE %-3d   BOOTE %-2d",
            score, record, wave, boats);
    st_put(1, 0, buf, ST_WHITE);
    st_put(57, 0, pulse ? "SCHALLSTOSS: X" : "SCHALLSTOSS: -",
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

/* ---- Ein Schritt des Spiels ---- */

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

/* Schallstoss: draengt alle Quallen zurueck, einmal je Welle */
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

/* 1 = das Boot ist getroffen oder eine Qualle am Riff */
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

    /* Flaschenpost: 100 Punkte und eine Weile zwei Schuesse */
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

/* Quallen blubbern, je weniger es sind, desto schneller */
static void bubble(void)
{
    static int wait = 0, high = 0;

    if (--wait > 0 || sid_busy(3))
        return;
    wait = 5 + jellies * 2 / 3;
    high = !high;
    sid_play(3, high ? snd_blub : snd_blob);
}

/* ---- Tasten und Ablauf ---- */

/* Bild n Takte stehen lassen; ausser Q gelten dabei keine Tasten */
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

/* Ein Terminal meldet kein Loslassen einer Taste. Deshalb faehrt das Boot
   nach einem Tastendruck weiter, bis eine andere Richtung oder Halt kommt.
   0 = aufhoeren */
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
            middle(12, "  PAUSE - weiter mit einer Taste  ", ST_REVERSE);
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
    base -= 8 * FINE;           /* Luft holen */
    if (base < TOP * FINE)
        base = TOP * FINE;
}

/* 0 = Spieler hat aufgehoert */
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
        sprintf(buf, "WELLE %d", wave);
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
        middle(3, "Q U A L L E N A L A R M", ST_CYAN | ST_BOLD);
        middle(5, "Weltraumquallen treiben auf das Riff zu. Halte sie auf!",
               ST_WHITE);
        for (i = 0; i < 3; i++) {
            show[i].kind = i;
            show[i].place = i;
            show[i].x = 27;
            show[i].y = 7 + i * 3;
            draw_jelly(&show[i]);
        }
        st_put(36, 7, "Mondqualle     10 Punkte", ST_WHITE);
        st_put(36, 10, "Feuerqualle    20, zerfaellt in Larven", ST_WHITE);
        st_put(36, 13, "Glasqualle     40, kaum zu sehen", ST_WHITE);
        st_put(27, 16, "[~~]=", ST_GREEN | ST_BOLD);
        st_put(36, 16, "Flaschenpost  100 und Doppelschuss", ST_WHITE);
        middle(18, "Pfeile oder A/D fahren, Pfeil runter oder S haelt an",
               ST_WHITE);
        middle(19, "Leertaste schiesst   X Schallstoss   P Pause   Q Ende",
               ST_WHITE);
        middle(21, "LEERTASTE STARTET", ST_YELLOW | ST_BOLD);
        if (!sound)
            middle(22, "(ohne Ton: das Terminal ist nicht SIDTERM)", ST_BLUE);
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
        printf("QUALLEN braucht ein Terminal.\n");
        return 1;
    }
    sound = sound == ST_SOUND;
    while (title() && game()) {
        draw_all(0);
        middle(10, "                          ", ST_REVERSE);
        middle(11, "   DAS RIFF IST VERLOREN  ", ST_REVERSE);
        middle(12, "                          ", ST_REVERSE);
        sid_play(1, snd_over);
        linger(60);
        sid_quiet();
    }
    st_close();
    printf("Punkte: %ld   Rekord: %ld\n", score, record);
    return 1;                   /* unter VMS heisst 1 "gut" */
}
