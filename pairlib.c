/*
 * PAIRLIB.C - connects two programs, for games with two players
 *
 * Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
 *
 * On VMS each player owns a temporary mailbox and writes into the one of
 * the other player. This needs no privilege except TMPMBX. Games are found
 * by the message size of their mailbox, which is different for every game.
 * On Unix, for tests, sockets take the place of the mailboxes.
 *
 * The first character of each message is its kind:
 *   H hello, followed by the mailbox of the sender    Y accepted
 *   N refused, already playing                        B bye
 *   D data, followed by the text
 *
 * A game on another node is reached through the program PAIRNET there,
 * which passes the messages on. PAIRNET.C lists its messages.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "pairlib.h"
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

#define RAW 256                 /* room for one message */
#define JOIN_SECS 6             /* wait this long for the answer */

static int state = PR_NONE;
static int game_id = 0;
static char own[32] = "";       /* own mailbox */
static char error[80] = "";
static unsigned int peer = 0;   /* process on the other side */
static time_t since = 0;        /* start of joining, last check */
static int remote = 0;          /* 1 = pr_node has connected us */
static struct pr_game far[9];   /* open games there */
static struct pr_game found[9]; /* the same, still arriving */
static int fars = 0, founds = 0;

#ifdef ON_VMS
#include <iodef.h>
#include <descrip.h>
#include <dvidef.h>
extern int sys$assign();
extern int sys$crembx();
extern int sys$dassgn();
extern int sys$device_scan();
extern int sys$getdviw();
extern int sys$idtoasc();
extern int sys$qiow();
extern int sys$setrwm();

#define SIZE_BASE 1720          /* message size: this + number of the game */
#define QUOTA 2000              /* bytes the mailbox can hold */

static unsigned short in_chan = 0, out_chan = 0;

static void set_desc(struct dsc$descriptor_s *d, char *text, int len)
{
    d->dsc$w_length = len;
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = text;
}

/* One number about a device, -1 = not available */
static int device_info(int chan, char *name, int code)
{
    struct { unsigned short len, code; int *buf, *ret; int end; } item;
    struct dsc$descriptor_s dev;
    unsigned short iosb[4];
    int value, status;

    value = 0;
    item.len = 4;
    item.code = code;
    item.buf = &value;
    item.ret = 0;
    item.end = 0;
    if (name != NULL) {
        set_desc(&dev, name, strlen(name));
        status = sys$getdviw(0, 0, &dev, &item, iosb, 0, 0, 0);
    } else {
        status = sys$getdviw(0, chan, 0, &item, iosb, 0, 0, 0);
    }
    return (status & 1) && (iosb[0] & 1) ? value : -1;
}

static void user_name(int uic, char *text)
{
    struct dsc$descriptor_s d;
    unsigned short len;

    len = 0;
    set_desc(&d, text, 31);
    if (sys$idtoasc(uic, &len, &d, 0, 0, 0) & 1)
        text[len] = 0;
    else
        sprintf(text, "[%o,%o]", uic >> 16 & 0xFFFF, uic & 0xFFFF);
}

static int box_list(struct pr_game *list, int max)
{
    static char pattern[] = "*MBA*";
    struct dsc$descriptor_s want, found;
    unsigned int context[2];
    unsigned short len;
    char name[65], *p;
    int n;

    n = 0;
    context[0] = context[1] = 0;
    set_desc(&want, pattern, sizeof(pattern) - 1);
    set_desc(&found, name, 64);
    while (n < max &&
           (sys$device_scan(&found, &len, &want, 0, context) & 1)) {
        name[len] = 0;
        p = strrchr(name, 'A');
        if (p == NULL ||
            device_info(0, name, DVI$_DEVBUFSIZ) != SIZE_BASE + game_id ||
            device_info(0, name, DVI$_REFCNT) != 1)
            continue;           /* not ours, or somebody has joined */
        sprintf(list[n].where, "%d", atoi(p + 1));
        if (strcmp(list[n].where, own) == 0)
            continue;
        user_name(device_info(0, name, DVI$_OWNUIC), list[n].who);
        n++;
    }
    return n;
}

static int box_create(void)
{
    int status;

    /* Protection 0: every user may read and write */
    status = sys$crembx(0, &in_chan, SIZE_BASE + game_id, QUOTA, 0, 0, 0);
    if (!(status & 1)) {
        in_chan = 0;
        sprintf(error, "Cannot create a mailbox, status %%X%08X", status);
        return 0;
    }
    sprintf(own, "%d", device_info(in_chan, NULL, DVI$_UNIT));
    return 1;
}

/* Channel to a mailbox of this game, 0 = failed */
static int box_find(char *where)
{
    struct dsc$descriptor_s dev;
    unsigned short chan;
    char name[32];

    sprintf(name, "_MBA%d:", atoi(where));
    set_desc(&dev, name, strlen(name));
    chan = 0;
    if (!(sys$assign(&dev, &chan, 0, 0) & 1))
        return 0;
    if (device_info(chan, NULL, DVI$_DEVBUFSIZ) == SIZE_BASE + game_id)
        return chan;
    (void)sys$dassgn(chan);
    return 0;
}

static int box_write(int chan, char *text)
{
    unsigned short iosb[4];
    int status;

    /* A full mailbox must not stop the program */
    (void)sys$setrwm(1);
    status = sys$qiow(0, chan, IO$_WRITEVBLK | IO$M_NOW, iosb, 0, 0,
                      text, strlen(text), 0, 0, 0, 0);
    (void)sys$setrwm(0);
    return (status & 1) && (iosb[0] & 1);
}

static int box_connect(char *where)
{
    out_chan = box_find(where);
    return out_chan != 0;
}

static int box_send(char *text)
{
    return box_write(out_chan, text);
}

static void box_refuse(char *where)
{
    int chan;

    chan = box_find(where);
    if (chan == 0)
        return;
    (void)box_write(chan, "N");
    (void)sys$dassgn(chan);
}

/* Next message and its sender, -1 = none */
static int box_read(char *buf, unsigned int *sender)
{
    unsigned short iosb[4];
    int status;

    status = sys$qiow(0, in_chan, IO$_READVBLK | IO$M_NOW, iosb, 0, 0,
                      buf, RAW - 1, 0, 0, 0, 0);
    if (!(status & 1) || !(iosb[0] & 1))
        return -1;
    buf[iosb[1]] = 0;
    *sender = iosb[2] | (unsigned int)iosb[3] << 16;
    return iosb[1];
}

/* The mailbox of the other side stays as long as we use it, but then its
   owner is missing among the users */
static int box_gone(void)
{
    return device_info(out_chan, NULL, DVI$_REFCNT) < 2;
}

/* Nobody else can see that the game is taken: VMS counts the users */
static void box_taken(void)
{
}

static void box_close(void)
{
    if (out_chan != 0)
        (void)sys$dassgn(out_chan);
    if (in_chan != 0)
        (void)sys$dassgn(in_chan);
    in_chan = out_chan = 0;
}
#else
#include <sys/types.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <dirent.h>

static int in_fd = -1, out_fd = -1;

static void set_name(struct sockaddr_un *a, char *where)
{
    memset((char *)a, 0, sizeof(*a));
    a->sun_family = AF_UNIX;
    sprintf(a->sun_path, "/tmp/pair%d.%d", game_id, atoi(where));
}

static int box_find(char *where)
{
    struct sockaddr_un a;
    int fd;

    set_name(&a, where);
    fd = socket(AF_UNIX, SOCK_DGRAM, 0);
    if (fd >= 0 && connect(fd, (struct sockaddr *)&a, sizeof(a)) == 0)
        return fd;
    if (fd >= 0)
        close(fd);
    return -1;
}

static int box_list(struct pr_game *list, int max)
{
    char prefix[16];
    struct dirent *e;
    DIR *d;
    int n, fd;

    n = 0;
    sprintf(prefix, "pair%d.", game_id);
    d = opendir("/tmp");
    while (d != NULL && n < max && (e = readdir(d)) != NULL) {
        if (strncmp(e->d_name, prefix, strlen(prefix)) != 0)
            continue;
        sprintf(list[n].where, "%d", atoi(e->d_name + strlen(prefix)));
        fd = box_find(list[n].where);
        if (fd < 0 || strcmp(list[n].where, own) == 0) {
            if (fd >= 0)
                close(fd);
            continue;
        }
        close(fd);
        strcpy(list[n++].who, "UNIX");
    }
    if (d != NULL)
        closedir(d);
    return n;
}

static int box_create(void)
{
    struct sockaddr_un a;

    sprintf(own, "%d", (int)getpid());
    set_name(&a, own);
    unlink(a.sun_path);
    in_fd = socket(AF_UNIX, SOCK_DGRAM, 0);
    if (in_fd >= 0 && bind(in_fd, (struct sockaddr *)&a, sizeof(a)) == 0)
        return 1;
    strcpy(error, "Cannot create a socket");
    return 0;
}

static int box_connect(char *where)
{
    out_fd = box_find(where);
    return out_fd >= 0;
}

static int box_send(char *text)
{
    return send(out_fd, text, strlen(text), MSG_DONTWAIT) >= 0;
}

static void box_refuse(char *where)
{
    int fd;

    fd = box_find(where);
    if (fd >= 0) {
        (void)send(fd, "N", 1, MSG_DONTWAIT);
        close(fd);
    }
}

static int box_read(char *buf, unsigned int *sender)
{
    long n;

    *sender = 0;
    n = recv(in_fd, buf, RAW - 1, MSG_DONTWAIT);
    if (n < 0)
        return -1;
    buf[n] = 0;
    return (int)n;
}

static int box_gone(void)
{
    return !box_send("K");      /* unknown kinds are ignored */
}

static void box_taken(void)
{
    struct sockaddr_un a;

    set_name(&a, own);
    unlink(a.sun_path);
}

static void box_close(void)
{
    if (in_fd >= 0) {
        box_taken();
        close(in_fd);
    }
    if (out_fd >= 0)
        close(out_fd);
    in_fd = out_fd = -1;
}
#endif

/* ---- The same on every system ---- */

void pr_init(int game)
{
    pr_close();
    game_id = game;
}

/* Look for games on another node. An empty name leads back to the own
   node. Waits until the other node has answered */
int pr_node(char *node, char *user, char *password)
{
    char buf[20];

    pr_close();
    error[0] = 0;
    if (*node == 0)
        return 1;
    if (!ln_open(node, user, password, "PAIRNET")) {
        strncpy(error, ln_error(), sizeof(error) - 1);
        return 0;
    }
    remote = 1;
    fars = founds = 0;
    sprintf(buf, "I%d", game_id);
    (void)ln_send(buf);
    return 1;
}

/* The list arrives by itself every two seconds */
static void far_list(void)
{
    char buf[LN_MAX], *p;

    while (ln_recv(buf)) {
        if (buf[0] == 'E') {
            memcpy((char *)far, (char *)found, sizeof(far));
            fars = founds;
            founds = 0;
        } else if (buf[0] == 'G' && founds < 9) {
            p = strchr(buf, ' ');
            if (p == NULL)
                continue;
            *p++ = 0;
            sprintf(found[founds].where, "%d", atoi(buf + 1));
            strncpy(found[founds].who, p, 31);
            found[founds++].who[31] = 0;
        }
    }
    if (!ln_up()) {
        strcpy(error, "The connection to the other node has ended");
        state = PR_LOST;
    }
}

int pr_list(struct pr_game *list, int max)
{
    int i;

    if (!remote)
        return box_list(list, max);
    far_list();
    for (i = 0; i < fars && i < max; i++)
        list[i] = far[i];
    return i;
}

/* Like pr_recv, for a game on another node */
static int far_recv(char *text)
{
    char buf[LN_MAX];

    while ((state == PR_JOINING || state == PR_LINKED) && ln_recv(buf)) {
        if (buf[0] == 'Y' && state == PR_JOINING) {
            state = PR_LINKED;
            return 0;
        } else if (buf[0] == 'N' || buf[0] == 'B') {
            state = PR_LOST;
        } else if (buf[0] == 'D' && strlen(buf + 1) < PR_TEXT) {
            strcpy(text, buf + 1);
            return 1;
        }
    }
    if (state != PR_NONE && !ln_up())
        state = PR_LOST;
    return 0;
}

static int start(void)
{
    pr_close();
    error[0] = 0;
    peer = 0;
    if (box_create())
        return 1;
    pr_close();
    return 0;
}

int pr_open(void)
{
    if (!start())
        return 0;
    state = PR_WAITING;
    return 1;
}

int pr_join(char *where)
{
    char buf[40];

    if (remote) {
        sprintf(buf, "J%.30s", where);
        state = PR_JOINING;
        if (!ln_send(buf))
            state = PR_LOST;
        return 1;
    }
    if (!start())
        return 0;
    sprintf(buf, "H%s", own);
    if (!box_connect(where) || !box_send(buf)) {
        pr_close();
        strcpy(error, "This game does not exist any more");
        return 0;
    }
    since = time(NULL);
    state = PR_JOINING;
    return 1;
}

int pr_send(char *text)
{
    char buf[PR_TEXT + 1];

    if (state != PR_LINKED || strlen(text) >= PR_TEXT)
        return 0;
    buf[0] = 'D';
    strcpy(buf + 1, text);
    return remote ? ln_send(buf) : box_send(buf);
}

static void hello(char *where, unsigned int sender)
{
    if (state != PR_WAITING) {
        box_refuse(where);
    } else if (box_connect(where)) {
        if (box_send("Y")) {
            peer = sender;
            since = time(NULL);
            state = PR_LINKED;
            box_taken();
        }
    }
}

int pr_recv(char *text)
{
    char buf[RAW];
    unsigned int sender;
    int gone;

    if (remote)
        return far_recv(text);
    gone = 0;
    while (state == PR_WAITING || state == PR_JOINING ||
           state == PR_LINKED) {
        if (box_read(buf, &sender) < 0) {
            if (gone) {
                state = PR_LOST;
            } else if (state == PR_JOINING) {
                if (time(NULL) - since <= JOIN_SECS)
                    return 0;
                state = PR_LOST;
            } else if (state == PR_LINKED && time(NULL) != since) {
                since = time(NULL);
                gone = box_gone();      /* read what is left first */
            } else {
                return 0;
            }
        } else if (buf[0] == 'H') {
            hello(buf + 1, sender);
            if (state == PR_LINKED)
                return 0;       /* let the caller notice it first */
        } else if (state == PR_JOINING) {
            if (buf[0] == 'Y') {
                peer = sender;
                state = PR_LINKED;
                box_taken();
                return 0;
            } else if (buf[0] == 'N') {
                state = PR_LOST;
            }
        } else if (state == PR_LINKED && sender == peer) {
            if (buf[0] == 'B') {
                state = PR_LOST;
            } else if (buf[0] == 'D' && strlen(buf + 1) < PR_TEXT) {
                strcpy(text, buf + 1);
                return 1;
            }
        }
    }
    return 0;
}

int pr_state(void)
{
    return state;
}

void pr_close(void)
{
    if (remote)
        ln_close();             /* PAIRNET notices that */
    else if (state == PR_LINKED)
        (void)box_send("B");
    remote = 0;
    box_close();
    own[0] = 0;
    state = PR_NONE;
}

char *pr_where(void)
{
    return own;
}

char *pr_error(void)
{
    return error;
}
