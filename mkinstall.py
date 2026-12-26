"""Erzeugt SIDLIB_<n>.COM aus den Quellen. Aufruf: python3 mkinstall.py 1"""
import re,sys
n=sys.argv[1]
fs="sidlib.txt sidlib.h sidlib.c quallen.c ton.c sidvaxc.opt siddecc.opt sidbuild.com".split()
head='''$! SIDLIB_%s.COM - C-Bibliothek fuer SIDTERM und Quallenalarm
$! Copyright (c) 2026 Humpelschnurz, MIT-Lizenz, siehe SIDLIB.TXT
$!   @SIDLIB_%s [VAXC|DECC]
$ ON WARNING THEN GOTO INST_ABBRUCH
$ Z_SOLL = @@Z@@
$ C_SOLL = @@C@@
$!
$! Zuerst pruefen, ob diese Datei vollstaendig ankam
$ WRITE SYS$OUTPUT "Datei wird geprueft ..."
$ Z_IST = 0
$ C_IST = 0
$ ICH = F$ENVIRONMENT("PROCEDURE")
$ OPEN/READ/ERROR=INST_ABBRUCH SID_INST 'ICH'
$INST_LESEN:
$ READ/END_OF_FILE=INST_GELESEN SID_INST ZEILE
$ Z_IST = Z_IST + 1
$ C_IST = C_IST + F$LENGTH(ZEILE)
$ GOTO INST_LESEN
$INST_GELESEN:
$ CLOSE SID_INST
$ IF Z_IST .EQ. Z_SOLL .AND. C_IST .EQ. C_SOLL THEN GOTO INST_ANLEGEN
$ WRITE SYS$OUTPUT "Die Datei wurde bei der Uebertragung beschaedigt."
$ WRITE SYS$OUTPUT "  Zeilen:  ",Z_IST," statt ",Z_SOLL
$ WRITE SYS$OUTPUT "  Zeichen: ",C_IST," statt ",C_SOLL
$INST_ABBRUCH:
$ SET NOON
$ WRITE SYS$OUTPUT "Installation abgebrochen."
$ EXIT 44
$!
$INST_ANLEGEN:
'''%(n,n)
o=head
for f in fs:
    t=open(f).read()
    assert '$$ENDE$$' not in t and t.endswith('\n') and t.isascii() and '\t' not in t,f
    assert all(len(l)<80 and l==l.rstrip() for l in t.split('\n')),f
    o+='$ WRITE SYS$OUTPUT "%s"\n$ CREATE %s\n$ DECK/DOLLARS="$$ENDE$$"\n%s$$ENDE$$\n'%(f.upper(),f.upper(),t)
o+="$ SET NOON\n$ @SIDBUILD 'P1'\n$ EXIT\n"
o=o.replace('@@Z@@','%06d'%o.count('\n')).replace('@@C@@','000000')
o=o.replace('C_SOLL = 000000','C_SOLL = %06d'%(len(o)-o.count('\n')),1)
# Gegenprobe
L=o.split('\n')[:-1]
assert 'Z_SOLL = %06d\n'%len(L) in o and 'C_SOLL = %06d\n'%sum(map(len,L)) in o
for a,t in re.findall(r'\$ CREATE (\S+)\n\$ DECK/DOLLARS="\$\$ENDE\$\$"\n(.*?)\$\$ENDE\$\$\n',o,re.S): assert t==open(a.lower()).read()
for x in (head,open('sidbuild.com').read()):
    lab=re.findall(r'^\$(\w+):$',x,re.M)
    assert len(lab)==len(set(lab)) and set(re.findall(r'(?:GOTO|END_OF_FILE=|/ERROR=)\s*(\w+)',x))<=set(lab)
open('SIDLIB_%s.COM'%n,'w',newline='\n').write(o)
