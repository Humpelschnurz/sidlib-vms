/*
 * NETLINK.C - a connection to a program on another node (DECnet)
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 *
 * ln_open connects to NODE"USER PASSWORD"::"TASK=name". The other node
 * then runs the object of that name or, if there is none, name.COM in the
 * login directory of the user. The program there calls ln_accept. This
 * needs no privilege except NETMBX. On Unix, for tests, the program is
 * started on the same computer.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include "netlink.h"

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

static int up = 0;
static char error[100] = "";

/* Copies in capitals, 0 = characters that do not belong there */
static int copy_part(char *to, char *from, int max, int any)
{
    int c;

    for (; (c = *from & 0xFF) != 0; from++) {
        if (max-- <= 0 || c <= ' ' || c > 126 || c == '"')
            return 0;
        if (!any && !isalnum(c) && c != '$' && c != '_' && c != '.')
            return 0;
        *to++ = (char)(islower(c) ? toupper(c) : c);
    }
    *to = 0;
    return 1;
}

#ifdef ON_VMS
#include <iodef.h>
#include <descrip.h>
extern int sys$assign();
extern int sys$dassgn();
extern int sys$getmsg();
extern int sys$qio();

#define FLAG_IN  10             /* event flags */
#define FLAG_OUT 11
#define SLOTS    8              /* messages on their way */

static unsigned short chan = 0;
static char in_buf[LN_MAX];
static unsigned short in_iosb[4];
static char out_buf[SLOTS][LN_MAX];
static unsigned short out_iosb[SLOTS][4];

static void set_desc(struct dsc$descriptor_s *d, char *text, int len)
{
    d->dsc$w_length = len;
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = text;
}

/* A read is always waiting, in_iosb changes when it is done */
static void read_next(void)
{
    in_iosb[0] = 0;
    if (!(sys$qio(FLAG_IN, chan, IO$_READVBLK, in_iosb, 0, 0,
                  in_buf, LN_MAX - 1, 0, 0, 0, 0) & 1))
        up = 0;
}

static int link_open(char *name)
{
    struct dsc$descriptor_s d;
    unsigned short len;
    int i, status;

    set_desc(&d, name, strlen(name));
    status = sys$assign(&d, &chan, 0, 0);
    if (!(status & 1)) {
        chan = 0;
        len = 0;
        set_desc(&d, error, sizeof(error) - 1);
        (void)sys$getmsg(status, &len, &d, 1, 0);
        error[len] = 0;
        return 0;
    }
    for (i = 0; i < SLOTS; i++)
        out_iosb[i][0] = 1;
    up = 1;
    read_next();
    return up;
}

int ln_accept(void)
{
    ln_close();
    return link_open("SYS$NET");
}

static int link_call(char *node, char *user, char *password, char *task)
{
    char name[160];

    if (*user)
        sprintf(name, "%s\"%s %s\"::\"TASK=%s\"", node, user, password,
                task);
    else
        sprintf(name, "%s::\"TASK=%s\"", node, task);
    return link_open(name);
}

int ln_send(char *text)
{
    int i, len;

    len = strlen(text);
    if (!up || len >= LN_MAX)
        return 0;
    for (i = 0; i < SLOTS; i++)
        if (out_iosb[i][0] != 0 && !(out_iosb[i][0] & 1))
            up = 0;             /* an earlier message has failed */
    for (i = 0; i < SLOTS && out_iosb[i][0] == 0; i++)
        ;
    if (!up || i == SLOTS)
        return 0;
    strcpy(out_buf[i], text);
    out_iosb[i][0] = 0;
    if (!(sys$qio(FLAG_OUT, chan, IO$_WRITEVBLK, out_iosb[i], 0, 0,
                  out_buf[i], len, 0, 0, 0, 0) & 1)) {
        out_iosb[i][0] = 1;
        up = 0;
    }
    return up;
}

int ln_recv(char *text)
{
    if (!up || in_iosb[0] == 0)
        return 0;
    if (!(in_iosb[0] & 1)) {
        up = 0;
        return 0;
    }
    in_buf[in_iosb[1]] = 0;
    strcpy(text, in_buf);
    read_next();
    return 1;
}

void ln_close(void)
{
    if (chan != 0)
        (void)sys$dassgn(chan);
    chan = 0;
    up = 0;
}
#else
#include <sys/types.h>
#include <sys/socket.h>
#include <signal.h>
#include <unistd.h>

static int fd = -1;

int ln_accept(void)
{
    fd = 3;
    up = 1;
    return 1;
}

static int link_call(char *node, char *user, char *password, char *task)
{
    char path[80], *p;
    int pair[2];

    (void)user;
    /* For tests: node NOWHR does not exist, a password must be PASS */
    if (strcmp(node, "NOWHR") == 0 ||
        (*password && strcmp(password, "PASS") != 0)) {
        strcpy(error, "login information invalid at remote node");
        return 0;
    }
    if (socketpair(AF_UNIX, SOCK_SEQPACKET, 0, pair) != 0)
        return 0;
    signal(SIGCHLD, SIG_IGN);
    sprintf(path, "./%s", task);
    for (p = path; *p; p++)
        *p = (char)tolower(*p);
    if (fork() == 0) {
        close(pair[0]);
        (void)dup2(pair[1], 3);
        execl(path, path, (char *)NULL);
        _exit(1);
    }
    close(pair[1]);
    fd = pair[0];
    up = 1;
    return 1;
}

int ln_send(char *text)
{
    if (!up || strlen(text) >= LN_MAX)
        return 0;
    if (send(fd, text, strlen(text), MSG_DONTWAIT | MSG_NOSIGNAL) < 0)
        up = 0;
    return up;
}

int ln_recv(char *text)
{
    long n;

    if (!up)
        return 0;
    n = recv(fd, text, LN_MAX - 1, MSG_DONTWAIT);
    if (n == 0)
        up = 0;
    if (n <= 0)
        return 0;
    text[n] = 0;
    return 1;
}

void ln_close(void)
{
    if (fd >= 0)
        close(fd);
    fd = -1;
    up = 0;
}
#endif

int ln_open(char *node, char *user, char *password, char *task)
{
    char n[32], u[33], p[33];

    ln_close();
    error[0] = 0;
    if (*node == 0 || !copy_part(n, node, 31, 0) ||
        !copy_part(u, user, 32, 0) || !copy_part(p, password, 32, 1)) {
        strcpy(error, "Not a valid node, user or password");
        return 0;
    }
    return link_call(n, u, p, task);
}

int ln_up(void)
{
    return up;
}

char *ln_error(void)
{
    return error;
}
