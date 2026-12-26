# Nur fuer Tests unter Unix. Unter VMS: @SIDBUILD
CFLAGS = -std=c89 -pedantic -Wall -Wextra -O2
all: quallen ton
quallen: quallen.c sidlib.c sidlib.h
	$(CC) $(CFLAGS) -o quallen quallen.c sidlib.c
ton: ton.c sidlib.c sidlib.h
	$(CC) $(CFLAGS) -o ton ton.c sidlib.c
