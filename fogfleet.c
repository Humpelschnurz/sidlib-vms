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

#define FRAME   50              /* ms */
#define SIZE    10              /* squares per side */
#define SHIPS   7
#define NAME    12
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

static int phase, my_turn, cur_x, cur_y, tick;
static int placing, down;       /* ship being placed and its direction */
static int foe_ready, foe_again, again, guest, rounds;
static int wins, losses, won;
static int side, shot_x, shot_y, flight, burst, asked, result;
static int asking;              /* 1 = "really leave?" */
static char me[NAME + 1], other[NAME + 1], note[81];
static char node[8];            /* where we look for games, "" = here */
static int sound;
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

static void middle(int y, char *s, int attr)
{
    st_put((ST_COLS - (int)strlen(s)) / 2, y, s, attr);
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
                dots[tick / 10 & 3]);
        help = "Q quit";
    } else if (phase == BATTLE && my_turn) {
        strcpy(buf, asked || burst > 0 ? "Fire!" : "YOUR TURN");
        help = "Arrows or a square such as C7 aim   SPACE fires   "
               "R repaint   Q quit";
    } else if (phase == BATTLE) {
        sprintf(buf, "%s is aiming%s", other, dots[tick / 10 & 3]);
        attr = ST_WHITE;
        help = "R repaint   Q quit";
    } else if (phase == OVER) {
        strcpy(buf, won ? "  VICTORY! The fog lifts, the sea is yours.  " :
               "  Your last ship is gone. The sea is lost.  ");
        attr = ST_REVERSE | ST_BOLD;
        help = again ? "Waiting for the answer   Q quit" :
               "N new battle   Q quit";
    }
    middle(18, buf, attr);
    middle(20, note, ST_WHITE);
    middle(22, help, ST_WHITE);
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

    tick++;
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
    middle(18, "      THE OTHER FLEET HAS LEFT - PRESS SPACE      ",
           ST_REVERSE);
    middle(20, "                                                  ", 0);
    middle(22, "                                                  "
           "                    ", 0);
    st_show();
    while ((c = st_key()) != ' ' && c != 'q' && c != 'Q' && !st_break())
        st_frame(FRAME);
}

/* ---- Lobby: open a game or join one ---- */

static void draw_title(void)
{
    static char *ship[] = {
        "        |    |        ",
        "      __|____|__      ",
        "  ___|__o__o__o_|____ ",
        "  \\                 / ",
        "   \\_______________/  " };
    int i, x, y;

    st_clear();
    middle(1, "F O G   F L E E T", ST_CYAN | ST_BOLD);
    middle(2, "Two fleets search for each other in the fog", ST_WHITE);
    for (i = 0; i < 5; i++)
        st_put(29, 4 + i, ship[i], ST_WHITE | ST_BOLD);
    /* Banks of fog drift past */
    for (y = 0; y < 5; y++)
        for (i = 0; i < 4; i++) {
            x = (i * 23 + y * 13 + tick / 10 * (y & 1 ? 1 : 2)) % 92 - 12;
            st_put(x, 4 + y, "aaaaaaaaaaa", ST_BLUE | ST_GRAPH);
        }
}

/* One line of input at x, y. 0 = given up with ESC or CTRL/C */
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
        st_frame(FRAME);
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
static void choose_node(void)
{
    char user[33], password[33];

    node[0] = user[0] = password[0] = 0;
    draw_title();
    middle(10, "Join a game on another node", ST_WHITE | ST_BOLD);
    middle(17, "Leave the user empty if PAIRNET is an object there",
           ST_WHITE);
    middle(18, "or if you have a proxy account", ST_WHITE);
    middle(22, "RETURN next   ESC back", ST_WHITE);
    if (input(12, "Node:", node, 6, 0) && node[0] &&
        input(13, "User:", user, 12, 0) &&
        (user[0] == 0 || input(14, "Password:", password, 31, 1))) {
        middle(20, "Connecting ...", ST_YELLOW | ST_BOLD);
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
static int lobby(int *opened)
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
        draw_title();
        if (i == PR_WAITING) {
            sprintf(buf, "Your game is open, number %s", pr_where());
            middle(12, buf, ST_YELLOW | ST_BOLD);
            middle(14, "Waiting for the second player: RUN FOGFLEET at "
                   "another terminal", ST_WHITE);
            middle(22, "Q back", ST_WHITE);
        } else if (i == PR_JOINING) {
            middle(12, "Connecting ...", ST_YELLOW | ST_BOLD);
        } else {
            sprintf(buf, "%s%s%s", games ? "Open games" :
                    "There is no open game yet", node[0] ? " on node " : "",
                    node);
            middle(10, buf, ST_WHITE | ST_BOLD);
            for (c = 0; c < games; c++) {
                sprintf(buf, "%d   %-12.12s  (number %s)", c + 1,
                        list[c].who, list[c].where);
                st_put(26, 11 + c, buf, ST_GREEN | ST_BOLD);
            }
            middle(21, note, ST_RED | ST_BOLD);
            middle(22, games ?
                   "O open a new game   1-9 join   N other node   Q quit" :
                   "O open a new game   N other node   Q quit",
                   ST_YELLOW | ST_BOLD);
            if (!sound)
                middle(23, "(no sound: this terminal is not SIDTERM)",
                       ST_BLUE);
        }
        st_show();
        st_frame(FRAME);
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
                choose_node();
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

int main(void)
{
    char *s;
    int opened, i;

    sound = st_open();
    if (sound == ST_NOTERM) {
        printf("FOGFLEET needs a terminal.\n");
        return 1;
    }
    sound = sound == ST_SOUND;
    s = getenv("USER");
    if (s == NULL || *s == 0)
        s = "PLAYER";
    for (i = 0; i < NAME && s[i]; i++)
        me[i] = s[i];
    me[i] = 0;
    pr_init(PR_FOGFLEET);
    while (!leave && lobby(&opened)) {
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
