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
