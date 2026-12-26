"""Plays Jellyfish Alarm in a pseudo terminal. Needs Linux and pyte (pip).
Usage: python3 tests/bot.py ./jellyfish SECONDS sid|mute|intr
  sid = answer like SIDTERM, mute = like a plain VT100, intr = end with CTRL/C
Writes screens (title.txt, g00.txt ...) and tones.txt to the current directory.
"""
import pty,os,sys,time,select,re,tty,fcntl,termios,struct,pyte
exe,secs,mode=sys.argv[1],float(sys.argv[2]),sys.argv[3]
pid,fd=pty.fork()
if pid==0:
    os.environ['STUB_BUNDLE']='1'; os.execv(exe,[exe])
fcntl.ioctl(fd,termios.TIOCSWINSZ,struct.pack('HHHH',24,80,0,0)); tty.setraw(fd)
tc=termios.tcgetattr(fd); tc[3]|=termios.ISIG; termios.tcsetattr(fd,termios.TCSANOW,tc)  # CTRL/C
scr=pyte.Screen(80,24); st=pyte.ByteStream(scr); st.select_other_charset('@')
raw=b'';tones=[];t0=time.time();nxt=t0+1;shots=[];sizes=[];last=0;d=None;started=0;nshot=0;asked=0
def feed(b):
    global asked
    for m in re.finditer(rb'\x1b_(S.*?)\x1b\\',b,re.S): tones.append((time.time()-t0,m[1].decode()))
    if b'\x1b[c' in b and not asked:
        asked=1; os.write(fd,b'\x1b[?62;1;6c' if mode!='mute' else b'\x1b[?1;2c')
    st.feed(re.sub(rb'\x1b_.*?\x1b\\|\x1b\[c',b'',b))
def snap(n): open(f'{n}.txt','w').write('\n'.join(scr.display)+'\n')
pend=b''
while time.time()-t0<secs:
    if select.select([fd],[],[],.01)[0]:
        try:b=os.read(fd,65536)
        except OSError:break
        raw+=b;sizes.append(len(b));pend+=b
        i=pend.rfind(b'\x1b_'); 
        if i>=0 and b'\x1b\\' not in pend[i:]: continue
        feed(pend);pend=b''
    now=time.time()
    L=scr.display
    if any('PRESS SPACE TO START' in l for l in L):
        if not started or now-started>3:
            if now-t0>1: snap('title'); os.write(fd,b' '); started=now
        continue
    if now-last>.05 and started:
        last=now
        boat=re.search(r'\\_____/',L[22])
        if boat:
            bx=boat.start()+3; tg=[m.start()+2 for l in L[1:21] for m in re.finditer(r'\(o_o\)|\{\^\^\^\}|<: :>|\{\*\}|\}\*\{| \. \.',l)]
            if tg:
                x=min(tg,key=lambda q:abs(q-bx)); w=b'\x1b[C' if x>bx else b'\x1b[D' if x<bx else b's'
                if w!=d: os.write(fd,w); d=w
                if abs(x-bx)<=4: os.write(fd,b' ')
        if now>nxt: snap('g%02d'%nshot);nshot+=1;nxt=now+secs/12
if mode=='intr': os.write(fd,b'\x03')
else: os.write(fd,b'q'); time.sleep(.7); os.write(fd,b'q')
e=time.time()+3
while time.time()<e:
    try:
        if select.select([fd],[],[],.1)[0]:
            b=os.read(fd,65536); raw+=b; feed(b)
    except OSError:break
print('exit',os.waitpid(pid,os.WNOHANG),'bytes/s',len(raw)/secs,'maxread',max(sizes),'tones',len(tones),'tail',raw[-60:])
print(scr.display[0]); print(scr.display[23],scr.display[22])
open('tones.txt','w').write('\n'.join('%.3f %s'%x for x in tones))
