/*
 * NETLINK.H - a connection to a program on another node (DECnet)
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 */
#ifndef NETLINK_H
#define NETLINK_H

#define LN_MAX 200              /* longest message, including the 0 */

/* All return 0 when they fail */
int   ln_open(char *node, char *user, char *password, char *task);
int   ln_accept(void);          /* in the program that was called */
int   ln_send(char *text);      /* never waits */
int   ln_recv(char *text);      /* 1 = a message has arrived. Never waits */
int   ln_up(void);              /* 1 = connected */
void  ln_close(void);
char *ln_error(void);           /* why ln_open failed */

#endif
