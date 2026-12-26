# SIDLIB

A small C library for programs on VAX/VMS that run in the DECnet terminal
[SIDTERM](https://github.com/Humpelschnurz/vms-decnet-tools): screen, keys,
timing and SID 6581 sound. The sound travels as an invisible control sequence
in the terminal data and is played by the PC.

Two examples are included:

- **Jellyfish Alarm**, an arcade game with 20 frames per second: space
  jellyfish drift down towards the reef.
- **ORGAN**, the smallest example: the keyboard as an organ.

[Deutsche Fassung](LIESMICH.md)

## Status

Version 1 was tested on a VAX with VMS 5.5-2H4 and DEC C: builds without
messages, the game keeps its 20 frames per second, sound works through SIDTERM.
**VAX C has not been tested yet**, neither has Alpha; the build procedure
contains a branch for both. Version 2 translates all texts and comments into
English and renames the examples; the program logic is unchanged.

Sound needs SIDTERM 0.9 or later. On any other terminal from VT100 upwards
everything runs silently. The game sends about 5000 characters per second, too
many for a serial line at 9600 baud.

## Installing on VMS

Copy [`SIDLIB_2.COM`](SIDLIB_2.COM) to the VAX as a text file. It contains all
sources, checks itself for transfer errors and then builds:

    $ @SIDLIB_2             ! add VAXC or DECC to choose the compiler
    $ RUN JELLYFISH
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

## Files

| File | Contents |
|---|---|
| `SIDLIB_2.COM` | ready-made installation file, generated from the sources |
| `sidlib.h`, `sidlib.c` | the library |
| `jellyfish.c`, `organ.c` | the examples |
| `sidlib.txt`, `liesmich.txt` | manual in English and German, part of the installation file |
| `sidbuild.com`, `*.opt` | build procedure and linker options for VMS |
| `mkinstall.py` | `python3 mkinstall.py 3` creates `SIDLIB_3.COM` |
| `makefile` | builds the examples on Linux, for testing |
| `tests/bot.py` | plays the game in a pseudo terminal on Linux |
| `tests/tempo.c` | measures the frame rate, also on VMS |

## License

MIT, see [LICENSE](LICENSE). Copyright (c) 2026 Humpelschnurz.
