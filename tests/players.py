"""Two or more players in pseudo terminals, for duel.py and dive.py."""
import pty,os,sys,time,select,re,tty,fcntl,termios,struct,pyte
exe=sys.argv[1]; pre=os.path.basename(exe)[0]     # screens are called d_<pre>_*.txt
both=[]                                           # everybody who is watched by wait
class P:
    def __init__(s,name,sid):
        s.name,s.sid,s.pend,s.asked,s.tones,s.n,s.t0=name,sid,b'',0,[],0,time.time()
        s.pid,s.fd=pty.fork()
        if s.pid==0:
            os.environ['USER']=name; os.execv(exe,[exe])
        fcntl.ioctl(s.fd,termios.TIOCSWINSZ,struct.pack('HHHH',24,80,0,0)); tty.setraw(s.fd)
        s.scr=pyte.Screen(80,24); s.st=pyte.ByteStream(s.scr); s.st.select_other_charset('@')
    def poll(s):
        while select.select([s.fd],[],[],0)[0]:
            try: b=os.read(s.fd,65536)
            except OSError: return
            s.n+=len(b); s.pend+=b
        i=s.pend.rfind(b'\x1b_')
        if i>=0 and b'\x1b\\' not in s.pend[i:]: return
        b,s.pend=s.pend,b''
        s.tones+=[(time.time()-s.t0,m[1].decode()) for m in re.finditer(rb'\x1b_(S.*?)\x1b\\',b,re.S)]
        if b'\x1b[c' in b and not s.asked:
            s.asked=1; os.write(s.fd,b'\x1b[?62;1;6c' if s.sid else b'\x1b[?1;2c')
        s.st.feed(re.sub(rb'\x1b_.*?\x1b\\|\x1b\[c',b'',b))
    def key(s,k): os.write(s.fd,k.encode())
    def text(s): return '\n'.join(s.scr.display)
    def snap(s,n): open('d_%s_%s_%s.txt'%(pre,n,s.name),'w').write(s.text()+'\n')
    def grid(s,x0): d=s.scr.display; return [[d[5+y][x0+3*x:x0+3*x+3] for x in range(10)] for y in range(10)]
def wait(f,secs=15,what=''):
    e=time.time()+secs
    while time.time()<e:
        for p in both: p.poll()
        if f(): return
        time.sleep(.01)
    for p in both: print(p.text())
    sys.exit('TIMEOUT '+what)
def has(p,t): return lambda: t in p.text()
