"""Creates SIDLIB_<n>.COM from the sources. Usage: python3 mkinstall.py 5"""
import re,sys
n=sys.argv[1]
fs="sidlib.txt liesmich.txt sidlib.h sidlib.c pairlib.h pairlib.c netlink.h netlink.c lobby.h lobby.c jellyfish.c fogfleet.c pearls.c pairnet.c organ.c sidvaxc.opt siddecc.opt sidbuild.com".split()
head='''$! SIDLIB_%s.COM - C library for SIDTERM, and three games
$! Copyright (c) 2026 Humpelschnurz, MIT License, see SIDLIB.TXT
$!   @SIDLIB_%s [VAXC|DECC]
$ ON WARNING THEN GOTO INST_ABORT
$ L_WANT = @@L@@
$ C_WANT = @@C@@
$!
$! First check that this file arrived complete
$ WRITE SYS$OUTPUT "Checking this file ..."
$ L_HAVE = 0
$ C_HAVE = 0
$ SELF = F$ENVIRONMENT("PROCEDURE")
$ OPEN/READ/ERROR=INST_ABORT SID_INST 'SELF'
$INST_READ:
$ READ/END_OF_FILE=INST_COMPLETE SID_INST LINE
$ L_HAVE = L_HAVE + 1
$ C_HAVE = C_HAVE + F$LENGTH(LINE)
$ GOTO INST_READ
$INST_COMPLETE:
$ CLOSE SID_INST
$ IF L_HAVE .EQ. L_WANT .AND. C_HAVE .EQ. C_WANT THEN GOTO INST_CREATE
$ WRITE SYS$OUTPUT "This file was damaged during the transfer."
$ WRITE SYS$OUTPUT "  Lines:      ",L_HAVE," instead of ",L_WANT
$ WRITE SYS$OUTPUT "  Characters: ",C_HAVE," instead of ",C_WANT
$INST_ABORT:
$ SET NOON
$ WRITE SYS$OUTPUT "Installation aborted."
$ EXIT 44
$!
$INST_CREATE:
'''%(n,n)
o=head
for f in fs:
    t=open(f).read()
    assert '$$END$$' not in t and t.endswith('\n') and t.isascii() and '\t' not in t,f
    assert all(len(l)<80 and l==l.rstrip() for l in t.split('\n')),f
    o+='$ WRITE SYS$OUTPUT "%s"\n$ CREATE %s\n$ DECK/DOLLARS="$$END$$"\n%s$$END$$\n'%(f.upper(),f.upper(),t)
o+="$ SET NOON\n$ @SIDBUILD 'P1'\n$ EXIT\n"
o=o.replace('@@L@@','%06d'%o.count('\n')).replace('@@C@@','000000')
o=o.replace('C_WANT = 000000','C_WANT = %06d'%(len(o)-o.count('\n')),1)
# Cross-check
L=o.split('\n')[:-1]
assert 'L_WANT = %06d\n'%len(L) in o and 'C_WANT = %06d\n'%sum(map(len,L)) in o
for a,t in re.findall(r'\$ CREATE (\S+)\n\$ DECK/DOLLARS="\$\$END\$\$"\n(.*?)\$\$END\$\$\n',o,re.S): assert t==open(a.lower()).read()
for x in (head,open('sidbuild.com').read()):
    lab=re.findall(r'^\$(\w+):$',x,re.M)
    assert len(lab)==len(set(lab)) and set(re.findall(r'(?:GOTO|END_OF_FILE=|/ERROR=)\s*(\w+)',x))<=set(lab)
open('SIDLIB_%s.COM'%n,'w',newline='\n').write(o)
