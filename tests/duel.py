"""Two players fight Fog Fleet in two pseudo terminals. Needs Linux and pyte.
Usage: python3 tests/duel.py ./fogfleet [BATTLES [net]]
  net = the second player comes from another node, through ./pairnet
One player answers like SIDTERM, the other like a plain VT100. The
players mostly know where to aim, so a battle takes about a minute. Checks
that both see the same battle, that a game cannot be joined twice and that a
crash of the other side is noticed; writes screens (d_*.txt) and tones (d_tones.txt).
"""
import pty,os,sys,time,select,re,tty,fcntl,termios,struct,random,pyte
exe=sys.argv[1]; battles=int(sys.argv[2]) if len(sys.argv)>2 else 1
net=len(sys.argv)>3; random.seed(7)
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
    def snap(s,n): open('d_%s_%s.txt'%(n,s.name),'w').write(s.text()+'\n')
    def grid(s,x0): d=s.scr.display; return [[d[5+y][x0+3*x:x0+3*x+3] for x in range(10)] for y in range(10)]
A,B=P('ALICE',1),P('BOB',0); both=(A,B)
def wait(f,secs=15,what=''):
    e=time.time()+secs
    while time.time()<e:
        for p in both: p.poll()
        if f(): return
        time.sleep(.01)
    for p in both: print(p.text())
    sys.exit('TIMEOUT '+what)
def has(p,t): return lambda: t in p.text()
wait(has(A,'O open')); wait(has(B,'O open'),what='lobby')
# Two guests want the same game, one gets it; then the host crashes
H,G=P('HOST',1),P('GUEST',0); both=(A,B,H,G)
wait(has(H,'O open')); H.key('o')
for p in(A,G): wait(has(p,'1   '),what='list')
A.key('1'); G.key('1')
wait(lambda: sum('number 1 of 7' in p.text() for p in(A,G))==1 and sum('Somebody else' in p.text() or 'not exist' in p.text() for p in(A,G))==1,what='race')
os.kill(H.pid,9); wait(lambda: any('HAS LEFT' in p.text() for p in(A,G)),what='crash')
x=A if 'HAS LEFT' in A.text() else G
x.key(' '); wait(has(x,'O open')); G.key('q'); time.sleep(.3); G.poll(); both=(A,B)
wait(has(B,'no open game'),what='empty list')
A.key('o'); wait(has(A,'Your game is open')); A.snap('wait'); A.key('q'); wait(has(A,'O open'))
wait(has(B,'no open game')); A.key('o')
wait(has(B,'1   ')); B.snap('lobby')
def enter(node,user='',pw=''):
    B.key('n'); wait(has(B,'Node:')); B.key(node+'\r'); wait(has(B,'User:')); B.key(user+'\r')
    if user: wait(has(B,'Password:')); B.key(pw+'\r')
if net:
    enter('NOWHR'); wait(has(B,'information invalid')); enter('VAX2','ME','WRONG'); wait(has(B,'information invalid'))
    B.key('n'); wait(has(B,'Node:')); B.key('\x1b'); wait(has(B,'O open'))
    enter('VAX2','ME','PASS'); wait(has(B,'on node')); wait(has(B,'1   ')); B.snap('net')
    assert 'PASS' not in B.text()
B.key('1')
print('lobby ok')
won={}
for r in range(battles):
    wait(has(A,'number 1 of 7')); wait(has(B,'number 1 of 7'))
    A.key('t '); wait(has(A,'number 2 of 7')); A.key(' ')          # does not fit here
    A.snap('place'); A.key('a'); B.key('a')
    for p in both: wait(has(p,'ready to sail'))
    A.key(' '); wait(has(A,'Waiting for the fleet')); wait(has(B,'fleet of ALICE is ready')); B.key(' ')
    wait(lambda: any('YOUR TURN' in p.text() for p in both))
    shots=0
    while not all('VICTORY' in p.text() or 'last ship is gone' in p.text() for p in both):
        wait(lambda: any('YOUR TURN' in p.text() or 'VICTORY' in p.text() for p in both),what='turn')
        for p in both:
            if 'YOUR TURN' not in p.text(): continue
            q=B if p is A else A
            if r==0 and shots==0 : p.key('q'); wait(has(p,'Really')); p.key('n'); wait(has(p,'YOUR TURN'))
            g=p.grid(45); fog=[(x,y) for y in range(10) for x in range(10) if '\u2592' in g[y][x]]
            near=[(x,y) for x,y in fog for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)) if 0<=x+dx<10 and 0<=y+dy<10 and '#' in g[y+dy][x+dx]]
            o=q.grid(5); t=[(x,y) for x,y in fog if o[y][x]!=' . ']
            x,y=random.choice(t if random.random()<.88 else near or fog)
            p.key('ABCDEFGHIJ'[x]+'1234567890'[y]+' '); shots+=1
            wait(has(p,'Fire!'))
            if shots in(1,9): 
                time.sleep(.3); p.poll(); q.poll(); p.snap('fly%d'%shots); q.snap('fly%d'%shots)
            wait(lambda: 'Fire!' not in p.text(),what='shot')
            time.sleep(.15)
            for z in both: z.poll()
            if shots in(8,30): p.snap('s%d'%shots); q.snap('s%d'%shots)
            break
    time.sleep(1.5)
    for p in both: p.poll(); p.snap('end%d'%r)
    # The loser must now see every ship of the winner, exactly as they are
    w=A if 'VICTORY' in A.text() else B; l=B if w is A else A
    won[w.name]=won.get(w.name,0)+1
    assert 'last ship' in l.text() and w.grid(5)!=l.grid(5)
    ships=lambda g: [[c.replace('O','=') if set(c)&set('<>=|/\\_') else '' for c in row] for row in g]
    assert ships(w.grid(5))==ships(l.grid(45)),'reveal differs'
    assert ships(l.grid(5))==ships(w.grid(45)),'sunk ships differ'
    print('battle',r+1,'won by',w.name,'after',shots,'shots;',A.scr.display[0][42:].strip())
    if r+1<battles: A.key('n'); wait(has(B,'wants another')); B.key('n')
A.key('q'); wait(has(B,'HAS LEFT')); B.snap('left'); B.key(' '); wait(has(B,'O open')); B.key('q'); time.sleep(.5); B.poll()
el=time.time()-A.t0
print('bytes/s',int(A.n/el),int(B.n/el),'tones',len(A.tones),len(B.tones),'exit',[os.waitpid(p.pid,os.WNOHANG) for p in both])
open('d_tones.txt','w').write('\n'.join('%.3f %s'%t for t in A.tones))
