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
