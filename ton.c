/*
 * TON.C - kleinstes Beispiel fuer SIDLIB: eine Tastatur als Orgel
 *
 * Copyright (c) 2026 Humpelschnurz, MIT-Lizenz, siehe SIDLIB.TXT
 */
#include <stdio.h>
#include <string.h>
#include "sidlib.h"

static struct sid_step hello[] = {
    { 120, 262, 0, SID_PULSE },
    { 120, 330, 0, SID_PULSE },
    { 120, 392, 0, SID_PULSE },
    { 300, 523, 0, SID_PULSE },
    { 0, 0, 0, 0 }
};

int main(void)
{
    static char keys[] = "ASDFGHJK";
    static int hz[] = { 262, 294, 330, 349, 392, 440, 494, 523 };
    char *p;
    int c;

    c = st_open();
    if (c == ST_NOTERM) {
        printf("TON braucht ein Terminal.\n");
        return 1;
    }
    st_put(5, 3, "SIDLIB - Orgel", ST_BOLD | ST_YELLOW);
    st_put(5, 5, "A S D F G H J K  spielen, Leertaste = still, Q = Ende", 0);
    if (c != ST_SOUND)
        st_put(5, 7, "Das Terminal ist nicht SIDTERM, es bleibt still.", 0);
    st_show();

    sid_volume(12);
    sid_pulse(1, 1024);
    sid_env(1, 1, 9, 6, 9);
    sid_play(1, hello);

    for (;;) {
        st_frame(30);
        c = st_key();
        if (st_break() || c == 'q' || c == 'Q')
            break;
        if (c == ' ')
            sid_off(1);
        if (c >= 'a' && c <= 'z')
            c -= 32;
        p = c > 32 && c < 127 ? strchr(keys, c) : NULL;
        if (p != NULL)
            sid_on(1, hz[p - keys], SID_PULSE);
    }
    st_close();
    return 1;                   /* unter VMS heisst 1 "gut" */
}
