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
