/* TEMPO.C - misst, wie viele Bilder je Sekunde Quallenalarm schafft */
#define main quallen_main
#include "quallen.c"
#undef main

static long worst;

/* n Bilder von selbst spielen, Takt ms. Liefert die Dauer. */
static long run(int n, int ms)
{
    long start, last, now;
    int i;

    worst = 0;
    start = last = st_ms();
    for (i = 0; i < n && !st_break(); i++) {
        (void)keys();
        if (jellies == 0) {
            wave++;
            wave_start();
        }
        tick++;
        if (i % 40 == 0)
            boat_dir = i % 80 ? -1 : 1;
        if (i % 6 == 0)
            fire();
        boat_x += boat_dir;
        move_shots();
        (void)move_enemies();
        if (base > 8 * FINE)
            base = TOP * FINE;
        bubble();
        draw_all(1);
        st_show();
        st_frame(ms);
        now = st_ms();
        if (now - last > worst)
            worst = now - last;
        last = now;
    }
    return st_ms() - start;
}

int main(void)
{
    long a, aw, b, bw, c, cw;
    int s;

    s = st_open();
    sound = s == ST_SOUND;
    sound_setup();
    next_boat = 99999L;
    boats = 3;
    boat_x = 30;
    wave = 1;
    wave_start();
    a = run(400, FRAME);
    aw = worst;
    b = run(200, 0);
    bw = worst;
    wave = 4;
    wave_start();
    c = run(400, FRAME);
    cw = worst;
    st_close();
    printf("TON %d\n", s);
    printf("TAKT 50, WELLE 1: 400 BILDER %ld MS, LAENGSTES %ld\n", a, aw);
    printf("OHNE TAKT:        200 BILDER %ld MS, LAENGSTES %ld\n", b, bw);
    printf("TAKT 50, WELLE 4: 400 BILDER %ld MS, LAENGSTES %ld\n", c, cw);
    printf("MESSUNG ENDE\n");
    return 1;
}
