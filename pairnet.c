/*
 * PAIRNET.C - lets players on other nodes join the open games of this one
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 *
 * DECnet starts this program when somebody connects to TASK=PAIRNET. It
 * passes messages between the network and the game, see PAIRLIB.C.
 *   from the guest:  I number of the kind of game    J game to join
 *   to the guest:    G game, user    E end of the list
 *                    Y accepted      N refused
 *   both ways:       D text          B bye
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "netlink.h"
#include "pairlib.h"
#include "sidlib.h"

#define PAUSE 40                /* ms between two looks */
#define IDLE_SECS 900           /* a guest who only looks at the list */

static void send_list(void)
{
    struct pr_game list[9];
    char buf[LN_MAX];
    int i, n;

    n = pr_list(list, 9);
    for (i = 0; i < n; i++) {
        sprintf(buf, "G%.31s %.31s", list[i].where, list[i].who);
        (void)ln_send(buf);
        if (i % 4 == 3)
            st_frame(PAUSE);    /* do not send too much at once */
    }
    (void)ln_send("E");
}

int main(void)
{
    char buf[LN_MAX], text[PR_TEXT];
    time_t start, next;
    int game, linked;

    if (!ln_accept())
        return 1;
    game = linked = 0;
    start = time(NULL);
    next = 0;
    while (ln_up()) {
        while (ln_recv(buf)) {
            if (buf[0] == 'I' && game == 0) {
                game = atoi(buf + 1);
                if (game < 1 || game > 50)
                    return 1;
                pr_init(game);
            } else if (buf[0] == 'J' && game && pr_state() == PR_NONE) {
                if (!pr_join(buf + 1))
                    game = -1;
            } else if (buf[0] == 'D' && linked) {
                (void)pr_send(buf + 1);
            } else if (buf[0] == 'B') {
                pr_close();
                return 1;
            }
        }
        if (game > 0 && pr_state() == PR_NONE) {
            if (time(NULL) >= next) {
                send_list();
                next = time(NULL) + 2;
            }
            if (time(NULL) - start > IDLE_SECS)
                break;
        }
        while (pr_recv(text)) {
            sprintf(buf, "D%s", text);
            (void)ln_send(buf);
        }
        if (!linked && pr_state() == PR_LINKED) {
            linked = 1;
            (void)ln_send("Y");
        }
        if (game < 0 || pr_state() == PR_LOST) {
            (void)ln_send(linked ? "B" : "N");
            /* The guest hangs up when it has read this */
            for (game = 0; game < 100 && ln_up(); game++) {
                (void)ln_recv(buf);
                st_frame(PAUSE);
            }
            break;
        }
        st_frame(PAUSE);
    }
    pr_close();
    ln_close();
    return 1;
}
