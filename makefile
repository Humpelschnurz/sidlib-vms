# Only for tests on Unix. On VMS: @SIDBUILD
CFLAGS = -std=c89 -pedantic -Wall -Wextra -O2
all: jellyfish organ fogfleet pearls pairnet
jellyfish: jellyfish.c sidlib.c sidlib.h
	$(CC) $(CFLAGS) -o jellyfish jellyfish.c sidlib.c
organ: organ.c sidlib.c sidlib.h
	$(CC) $(CFLAGS) -o organ organ.c sidlib.c
PAIR = pairlib.c netlink.c sidlib.c
fogfleet: fogfleet.c lobby.c lobby.h $(PAIR) pairlib.h netlink.h sidlib.h
	$(CC) $(CFLAGS) -o fogfleet fogfleet.c lobby.c $(PAIR)
pearls: pearls.c lobby.c lobby.h $(PAIR) pairlib.h netlink.h sidlib.h
	$(CC) $(CFLAGS) -o pearls pearls.c lobby.c $(PAIR)
pairnet: pairnet.c $(PAIR) pairlib.h netlink.h sidlib.h
	$(CC) $(CFLAGS) -o pairnet pairnet.c $(PAIR)
