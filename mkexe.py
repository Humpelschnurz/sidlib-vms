"""Packs executables built on the VAX into one DCL file, for a release.

Usage: python3 mkexe.py DIRECTORY_WITH_THE_EXE_FILES
Creates SIDGAMES_VAX.COM and a ZIP file with it in the current directory.

The programs travel as text, so neither a PC nor FTP can spoil the record
format: on VMS the procedure writes them as fixed records of 512 bytes, as
the linker does. Run it in the directory of the sources.
"""
import re,struct,sys,zipfile
NAME="SIDGAMES_VAX"
ZIP="sidlib-5-games-vax.zip"
TITLE="Jellyfish Alarm, Fog Fleet, Sinking Pearls, ORGAN"
EXES="JELLYFISH FOGFLEET PEARLS PAIRNET ORGAN".split()
TEXTS="sidlib.txt liesmich.txt".split()
TAIL='''$! For players on other nodes, see SIDLIB.TXT
$ OPEN/WRITE VK_OUT PAIRNET.COM
$ WRITE VK_OUT "$ RUN ",HERE,"PAIRNET.EXE"
$ CLOSE VK_OUT
$ WRITE SYS$OUTPUT "Done. To play: RUN JELLYFISH, FOGFLEET or PEARLS"
'''
LICENSE="LICENSE"
# ---- from here on the same in cbmbasic-vms and sidlib-vms ----
HEAD='''$! @@NAME@@.COM - @@TITLE@@
$! Copyright (c) 2026 Humpelschnurz, MIT License
$!
$! For VAX only. Needs the run-time library of DEC C (DECC$SHR.EXE), but no
$! compiler. Copy this file to an empty directory on the VAX (FTP: ASCII
$! mode), SET DEFAULT to it and type:
$!   @@@NAME@@
$!
$ ON WARNING THEN GOTO VK_ABORT
$ ON CONTROL_Y THEN GOTO VK_ABORT
$ L_WANT = @@L@@
$ C_WANT = @@C@@
$ HERE = F$ENVIRONMENT("DEFAULT")
$ SELF = F$ENVIRONMENT("PROCEDURE")
$ IF F$GETSYI("HW_MODEL") .GE. 1024 THEN GOTO VK_NOVAX
$ IF F$SEARCH("SYS$SHARE:DECC$SHR.EXE") .EQS. "" THEN GOTO VK_NORTL
$!
$! First check that this file arrived complete
$ WRITE SYS$OUTPUT "Checking this file ..."
$ L_HAVE = 0
$ C_HAVE = 0
$ OPEN/READ VK_IN 'SELF'
$VK_COUNT:
$ READ/END_OF_FILE=VK_COUNTED VK_IN LINE
$ L_HAVE = L_HAVE + 1
$ C_HAVE = C_HAVE + F$LENGTH(LINE)
$ GOTO VK_COUNT
$VK_COUNTED:
$ CLOSE VK_IN
$ IF L_HAVE .EQ. L_WANT .AND. C_HAVE .EQ. C_WANT THEN GOTO VK_TEXTS
$ WRITE SYS$OUTPUT "This file was damaged during the transfer."
$ WRITE SYS$OUTPUT "  Lines:      ",L_HAVE," instead of ",L_WANT
$ WRITE SYS$OUTPUT "  Characters: ",C_HAVE," instead of ",C_WANT
$ WRITE SYS$OUTPUT "Please transfer it again (FTP, ASCII mode)."
$ GOTO VK_ABORT
$!
$VK_NOVAX:
$ WRITE SYS$OUTPUT "These programs run on VAX only. Please build from source."
$ GOTO VK_ABORT
$!
$VK_NORTL:
$ WRITE SYS$OUTPUT "SYS$SHARE:DECC$SHR.EXE is missing, the run-time library"
$ WRITE SYS$OUTPUT "of DEC C. Before VMS 6.1 it comes with the kit AACRT060."
$!
$VK_ABORT:
$ SET NOON
$ IF F$TRNLNM("VK_IN") .NES. "" THEN CLOSE VK_IN
$ IF F$TRNLNM("VK_OUT") .NES. "" THEN CLOSE VK_OUT
$ WRITE SYS$OUTPUT "Unpacking aborted."
$ EXIT 44
$!
$VK_TEXTS:
'''
UNPACK='''$!
$! The programs: hexadecimal longwords at the end of this file
$ CREATE VK_TEMP.FDL
$ DECK/DOLLARS="$$END$$"
FILE
        ORGANIZATION            sequential
RECORD
        BLOCK_SPAN              yes
        CARRIAGE_CONTROL        none
        FORMAT                  fixed
        SIZE                    512
$$END$$
$ ROW = "                                "
$ ROW[0,32]=0
$ ROW[32,32]=0
$ ROW[64,32]=0
$ ROW[96,32]=0
$ ROW[128,32]=0
$ ROW[160,32]=0
$ ROW[192,32]=0
$ ROW[224,32]=0
$ ZERO = ROW + ROW + ROW + ROW
$ ZERO = ZERO + ZERO + ZERO + ZERO
$ OPEN/READ VK_IN 'SELF'
$VK_SKIP:
$ READ/END_OF_FILE=VK_ABORT VK_IN LINE
$ IF LINE .NES. "$!VK_DATA" THEN GOTO VK_SKIP
$VK_NEXT:
$ READ/END_OF_FILE=VK_ABORT VK_IN LINE
$ KIND = F$EXTRACT(0,1,LINE)
$ IF KIND .EQS. "=" THEN GOTO VK_FILE
$ IF KIND .EQS. "." THEN GOTO VK_CLOSE
$ IF KIND .EQS. "*" THEN GOTO VK_ZERO
$ ROW[0,32]=%X'F$EXTRACT(0,8,LINE)'
$ ROW[32,32]=%X'F$EXTRACT(8,8,LINE)'
$ ROW[64,32]=%X'F$EXTRACT(16,8,LINE)'
$ ROW[96,32]=%X'F$EXTRACT(24,8,LINE)'
$ ROW[128,32]=%X'F$EXTRACT(32,8,LINE)'
$ ROW[160,32]=%X'F$EXTRACT(40,8,LINE)'
$ ROW[192,32]=%X'F$EXTRACT(48,8,LINE)'
$ ROW[224,32]=%X'F$EXTRACT(56,8,LINE)'
$ BLOCK = BLOCK + ROW
$ GOTO VK_FULL
$VK_ZERO:
$ BLOCK = BLOCK + F$EXTRACT(0,32*F$INTEGER(F$EXTRACT(1,2,LINE)),ZERO)
$VK_FULL:
$ IF F$LENGTH(BLOCK) .LT. 512 THEN GOTO VK_NEXT
$ WRITE/SYMBOL VK_OUT BLOCK
$ BLOCK = ""
$ GOTO VK_NEXT
$!
$VK_FILE:
$ FILE = F$ELEMENT(1," ",LINE)
$ SUM = F$ELEMENT(2," ",LINE)
$ WRITE SYS$OUTPUT FILE
$ CREATE/FDL=VK_TEMP.FDL 'FILE'
$ OPEN/APPEND VK_OUT 'FILE'
$ BLOCK = ""
$ GOTO VK_NEXT
$!
$VK_CLOSE:
$ CLOSE VK_OUT
$ IF F$SEARCH("SYS$SYSTEM:CHECKSUM.EXE") .EQS. "" THEN GOTO VK_MORE
$ CHECKSUM 'FILE'
$ IF CHECKSUM$CHECKSUM .EQS. SUM THEN GOTO VK_MORE
$ WRITE SYS$OUTPUT "Wrong checksum: ",CHECKSUM$CHECKSUM," instead of ",SUM
$ GOTO VK_ABORT
$VK_MORE:
$ IF LINE .NES. ".END" THEN GOTO VK_NEXT
$ CLOSE VK_IN
$ DELETE VK_TEMP.FDL;*
'''
o=HEAD.replace('@@NAME@@',NAME).replace('@@TITLE@@',TITLE)
texts={}
for f in TEXTS:
    t=open(f).read()
    assert '$$END$$' not in t and t.endswith('\n') and t.isascii() and '\t' not in t,f
    assert all(len(l)<80 and l==l.rstrip() for l in t.split('\n')),f
    texts[f.upper()]=t
    o+='$ WRITE SYS$OUTPUT "%s"\n$ CREATE %s\n$ DECK/DOLLARS="$$END$$"\n%s$$END$$\n'%(f.upper(),f.upper(),t)
o+=UNPACK+TAIL+'$ EXIT 1\n$!VK_DATA\n'
images={}
for n,e in enumerate(EXES):
    d=open('%s/%s.EXE'%(sys.argv[1],e),'rb').read()
    assert d and len(d)%512==0,e
    images[e+'.EXE']=d
    s=0
    for (v,) in struct.iter_unpack('<L',d): s^=v
    o+='= %s.EXE %d\n'%(e,s)
    for b in range(0,len(d),512):
        zero=0
        for r in range(b,b+512,32):
            row=d[r:r+32]
            if any(row):
                if zero: o+='*%d\n'%zero
                zero=0
                o+=''.join('%08X'%v for v in struct.unpack('<8L',row))+'\n'
            else: zero+=1
        if zero: o+='*%d\n'%zero
    o+='.END\n' if n==len(EXES)-1 else '.\n'
o=o.replace('@@L@@','%06d'%o.count('\n')).replace('@@C@@','000000')
o=o.replace('C_WANT = 000000','C_WANT = %06d'%(len(o)-o.count('\n')),1)
# Cross-check: counts, texts, labels, and the programs decoded again
L=o.split('\n')[:-1]
assert 'L_WANT = %06d\n'%len(L) in o and 'C_WANT = %06d\n'%sum(map(len,L)) in o
for a,t in re.findall(r'\$ CREATE (\S+)\n\$ DECK/DOLLARS="\$\$END\$\$"\n(.*?)\$\$END\$\$\n',o,re.S):
    assert a=='VK_TEMP.FDL' or texts[a]==t
code=HEAD+UNPACK+TAIL
lab=re.findall(r'^\$(\w+):$',code,re.M)
assert len(lab)==len(set(lab)) and set(re.findall(r'(?:GOTO|END_OF_FILE=)\s*(\w+)',code))<=set(lab)
back={}
for l in L[L.index('$!VK_DATA')+1:]:
    if l[0]=='=': f=l.split()[1]; back[f]=b''
    elif l[0]=='*': back[f]+=bytes(32*int(l[1:]))
    elif l[0]!='.': back[f]+=b''.join(struct.pack('<L',int(l[i:i+8],16)) for i in range(0,64,8))
assert back==images
open(NAME+'.COM','w',newline='\n').write(o)
# Line ends of the PC in the ZIP file, as FTP clients on Windows expect
with zipfile.ZipFile(ZIP,'w',zipfile.ZIP_DEFLATED) as z:
    for n,t in ((NAME+'.COM',o),('LICENSE.TXT',open(LICENSE).read())):
        i=zipfile.ZipInfo(n,(2026,12,27,0,0,0))
        i.compress_type=zipfile.ZIP_DEFLATED
        i.internal_attr=1       # text, for UNZIP -a
        i.external_attr=0o644<<16
        i.create_system=3
        z.writestr(i,t.replace('\n','\r\n'))
print(NAME+'.COM',len(L),'lines',ZIP)
