"""Two players fight Fog Fleet in two pseudo terminals. Needs Linux and pyte.
Usage: python3 tests/duel.py ./fogfleet [BATTLES [net]]
  net = the second player comes from another node, through ./pairnet
One player answers like SIDTERM, the other like a plain VT100. The
players mostly know where to aim, so a battle takes about a minute. Checks
that both see the same battle, that a game cannot be joined twice and that a
crash of the other side is noticed; writes screens (d_*.txt) and tones (d_f_tones.txt).
"""
import os,sys,time,random
from players import P,both,wait,has,exe
battles=int(sys.argv[2]) if len(sys.argv)>2 else 1
net=len(sys.argv)>3; random.seed(7)
A,B=P('ALICE',1),P('BOB',0); both[:]=(A,B)
wait(has(A,'O open')); wait(has(B,'O open'),what='lobby')
# Two guests want the same game, one gets it; then the host crashes
H,G=P('HOST',1),P('GUEST',0); both[:]=(A,B,H,G)
wait(has(H,'O open')); H.key('o')
for p in(A,G): wait(has(p,'1   '),what='list')
A.key('1'); G.key('1')
wait(lambda: sum('number 1 of 7' in p.text() for p in(A,G))==1 and sum('Somebody else' in p.text() or 'not exist' in p.text() for p in(A,G))==1,what='race')
os.kill(H.pid,9); wait(lambda: any('HAS LEFT' in p.text() for p in(A,G)),what='crash')
x=A if 'HAS LEFT' in A.text() else G
x.key(' '); wait(has(x,'O open')); G.key('q'); time.sleep(.3); G.poll(); both[:]=(A,B)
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
open('d_f_tones.txt','w').write('\n'.join('%.3f %s'%t for t in A.tones))
