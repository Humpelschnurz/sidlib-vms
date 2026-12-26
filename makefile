# Only for tests on Unix. On VMS: @SIDBUILD
CFLAGS = -std=c89 -pedantic -Wall -Wextra -O2
all: jellyfish organ
jellyfish: jellyfish.c sidlib.c sidlib.h
	$(CC) $(CFLAGS) -o jellyfish jellyfish.c sidlib.c
organ: organ.c sidlib.c sidlib.h
	$(CC) $(CFLAGS) -o organ organ.c sidlib.c
