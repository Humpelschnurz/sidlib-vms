# SIDLIB

A small C library for programs on VAX/VMS that run in the DECnet terminal
[SIDTERM](https://github.com/Humpelschnurz/vms-decnet-tools): screen, keys,
timing and SID 6581 sound. The sound travels as an invisible control sequence
in the terminal data and is played by the PC.

Four examples are included:

- **Jellyfish Alarm**, an arcade game with 20 frames per second: space
  jellyfish drift down towards the reef.
- **Fog Fleet**, the old pencil and paper game for two players: each sits at
  a terminal of the same VAX and searches for the fleet of the other in the fog.
- **Sinking Pearls**, four in a row for two players, connected the same way.
- **ORGAN**, the smallest example: the keyboard as an organ.

[Deutsche Fassung](LIESMICH.md)

## Status

Version 5 was built on a VAX with VMS 5.5-2H4 and DEC C without messages. Two
sessions played Fog Fleet and Sinking Pearls through SIDTERM with only `TMPMBX`
and `NETMBX`: on one node, and over DECnet between that VAX and a simulated one
(SIMH) with OpenVMS 7.3. The programs built on 5.5-2H4 ran on 7.3 unchanged. Two
different users on one node have not been tried yet. Jellyfish Alarm kept its 20
frames per second in version 1.
**VAX C has not
been tested yet**, neither has Alpha; the build procedure contains a branch for
both.

Sound needs SIDTERM 0.9 or later. On any other terminal from VT100 upwards
everything runs silently. The game sends about 5000 characters per second, too
many for a serial line at 9600 baud.

## The games without a compiler (VAX only)

The [releases](https://github.com/Humpelschnurz/sidlib-vms/releases) have the
ready-made games for VAX. They were built on VMS 5.5-2H4 and also ran on
OpenVMS VAX 7.3. They need the run-time library of DEC C (`DECC$SHR.EXE` and
`CMA$TIS_SHR.EXE` in `SYS$SHARE`). Older versions of VMS have not been tried.

Unpack the ZIP file on the PC, copy `SIDGAMES_VAX.COM` to an empty directory on
the VAX with FTP in ASCII mode and type there:

    $ @SIDGAMES_VAX
    $ RUN JELLYFISH

## Installing from source

Copy [`SIDLIB_5.COM`](SIDLIB_5.COM) to the VAX as a text file. It contains all
sources, checks itself for transfer errors and then builds:

    $ @SIDLIB_5             ! add VAXC or DECC to choose the compiler
    $ RUN JELLYFISH
    $ RUN FOGFLEET          ! two players, each at a terminal
    $ RUN PEARLS            ! the same
    $ RUN ORGAN

`@SIDBUILD` builds again later.

## Your own programs

    $ CC/DECC/PREFIX=ALL MYPROG
    $ LINK MYPROG,SIDLIB/LIBRARY

If the linker misses `DECC$` names, append `,SIDDECC.OPT/OPTIONS`. With VAX C
append `,SIDVAXC.OPT/OPTIONS`.

```c
#include "sidlib.h"

static struct sid_step laser[] = {
    { 110, 1500, 420, SID_SAWTOOTH },   /* ms, from Hz, to Hz, waveform */
    {  50,    0,   0, 0 },              /* Hz = 0 is a rest */
    {   0,    0,   0, 0 }               /* end */
};

int main(void)
{
    int c;

    if (st_open() == ST_NOTERM)
        return 1;
    sid_volume(12);                     /* silent without this */
    sid_env(1, 0, 6, 7, 5);
    for (;;) {
        c = st_key();                   /* key or ST_NOKEY, never waits */
        if (st_break() || c == 'q')
            break;
        if (c == ' ')
            sid_play(1, laser);         /* plays in the background */
        st_clear();                     /* draw the whole picture each time */
        st_put(5, 3, "Space = laser, q = quit", ST_RED | ST_BOLD);
        st_show();                      /* sends only what has changed */
        st_frame(50);                   /* 20 frames per second */
    }
    st_close();
    return 1;                           /* 1 means success on VMS */
}
```

### Screen (80 x 24, x and y start at 0)

| Call | Meaning |
|---|---|
| `st_open()` | returns `ST_NOTERM` (no terminal), `ST_SILENT` or `ST_SOUND` |
| `st_close()` | restores the terminal, also runs on `exit()` |
| `st_clear()` | empties the new picture |
| `st_put(x, y, text, attr)` | combine attributes with <code>&#124;</code>: `ST_RED` to `ST_WHITE`, `ST_BOLD`, `ST_UNDER`, `ST_BLINK`, `ST_REVERSE`, `ST_GRAPH` (VT100 line drawing) |
| `st_show()` | shows the new picture |
| `st_redraw()` | makes the next `st_show` paint everything |

### Keys and time

| Call | Meaning |
|---|---|
| `st_key()` | a character, `ST_UP`, `ST_DOWN`, `ST_LEFT`, `ST_RIGHT` or `ST_NOKEY`. A terminal does not report when a key is released |
| `st_break()` | 1 once CTRL/C was pressed |
| `st_ms()` | milliseconds since `st_open`, in steps of 10 |
| `st_frame(ms)` | waits for the next frame and keeps `sid_play` going, so call it regularly |

### Sound (voices 1 to 3)

| Call | Meaning |
|---|---|
| `sid_volume(0..15)` | call this first |
| `sid_env(voice, a, d, s, r)` | envelope, 0 to 15 each |
| `sid_pulse(voice, 0..4095)` | pulse width, needed for `SID_PULSE` |
| `sid_on(voice, hz, wave)` | `SID_TRIANGLE`, `SID_SAWTOOTH`, `SID_PULSE`, `SID_NOISE` |
| `sid_off(voice)` | releases the note |
| `sid_play(voice, steps)` | plays a sequence in the background |
| `sid_busy(voice)` | 1 while the sequence is playing |
| `sid_filter(cutoff, resonance, voices, mode)` | cutoff 0 to 2047; add up 1, 2, 4 for the voices; `SID_LOWPASS`, `SID_BANDPASS`, `SID_HIGHPASS` |
| `sid_poke(register, value)` | direct access, registers 0 to 24 |
| `sid_quiet()` | silence, all registers to 0 |
| `sid_flush()` | sends at once; `st_show` and `st_frame` do this anyway |

`st_open` asks the terminal for its type and sends sound only if SIDTERM
answers. To decide this yourself, before `RUN`:

    $ DEFINE SIDLIB_SOUND NO       ! never
    $ DEFINE SIDLIB_SOUND YES      ! always, without asking

## Playing Jellyfish Alarm

You lose a boat when a jellyfish reaches the reef or something hits you.

| Key | Action |
|---|---|
| Left/right arrow or A/D | move until another key is pressed |
| Down arrow or S | stop |
| Space or up arrow | shoot |
| X | sonic blast, pushes all of them back, once per wave |
| P, R, Q | pause, repaint, quit |

The message in a bottle at the top is worth 100 points and gives 12 seconds of
double shots. Every 2500 points earn another boat.

## Playing Fog Fleet

Both players start `RUN FOGFLEET`. One presses **O** to open a game, the other
sees it in the list and joins with its number. No special privilege is needed:
`TMPMBX` is enough, and every normal user has that.

| Key | Placing the ships | Battle |
|---|---|---|
| Arrows | move the ship | aim |
| A to J, 0 to 9 | | aim at a square such as C7 (0 = row 10) |
| Space | place, then start | fire |
| T, U, A | turn, undo, place the rest at random | |
| R, Q | repaint, quit | repaint, quit |

Ships must not touch each other, not even at the corners. A hit gives another
shot, water ends the turn. Around a sunk ship the fog clears by itself. The
guest opens the first battle, after that the loser of the last one.

## Playing Sinking Pearls

Two divers take turns dropping pearls between the kelp; four in a row win,
across, down or diagonal. `RUN PEARLS` starts like Fog Fleet. Left/right or 1 to
7 choose a lane, Space or arrow down drops the pearl, R, Q and N work as in Fog
Fleet. The guest has the white pearls and begins, after that the loser.

## Between two nodes

One player opens a game as usual. The other one, on another node, presses **N**
and enters node, user and password for the node of the game. Only `NETMBX` is
needed. There, somebody prepares this once: either copy `PAIRNET.COM`, made by
the build, to the login directory of that user, or let the system manager define
a DECnet object `PAIRNET`, then guests need no password. Details are in
[sidlib.txt](sidlib.txt).

## Two players in your own programs

`pairlib.h` connects two programs and passes short texts between them. The game
knows nothing about how that works; on VMS it is a pair of temporary mailboxes,
and DECnet between two nodes.

| Call | Meaning |
|---|---|
| `pr_init(number)` | number of your game, 1 to 50, the same on both sides |
| `pr_open()` | offers a game |
| `pr_list(list, max)`, `pr_join(where)` | finds open games, joins one |
| `pr_node(node, user, password)` | looks for games on another node |
| `pr_recv(text)` | 1 = a message has arrived; never waits, call it regularly |
| `pr_send(text)` | up to 99 characters |
| `pr_state()` | `PR_NONE`, `PR_WAITING`, `PR_JOINING`, `PR_LINKED`, `PR_LOST` |
| `pr_close()` | ends the connection |
| `pr_where()`, `pr_error()` | number of your own game, reason of a failure |

`lobby.h` has the start screen of both games, where players open and join.

## Files

| File | Contents |
|---|---|
| `SIDLIB_5.COM` | ready-made installation file, generated from the sources |
| `sidlib.h`, `sidlib.c` | the library |
| `pairlib.h`, `pairlib.c` | connection between two players |
| `netlink.h`, `netlink.c`, `pairnet.c` | connection by DECnet and the program that answers it |
| `lobby.h`, `lobby.c` | start screen for two players |
| `jellyfish.c`, `fogfleet.c`, `pearls.c`, `organ.c` | the examples |
| `sidlib.txt`, `liesmich.txt` | manual in English and German, part of the installation file |
| `sidbuild.com`, `*.opt` | build procedure and linker options for VMS |
| `mkinstall.py` | `python3 mkinstall.py 6` creates `SIDLIB_6.COM` |
| `mkexe.py` | `python3 mkexe.py DIRECTORY` packs the programs built on the VAX into the file for a release |
| `makefile` | builds the examples on Linux, for testing |
| `tests/bot.py` | plays the game in a pseudo terminal on Linux |
| `tests/duel.py` | lets two players fight Fog Fleet on Linux |
| `tests/dive.py` | lets two players play Sinking Pearls on Linux |
| `tests/tempo.c` | measures the frame rate, also on VMS |

## License

MIT, see [LICENSE](LICENSE). Copyright (c) 2026 Humpelschnurz.
