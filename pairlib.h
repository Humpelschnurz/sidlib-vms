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
