"""Two players play Sinking Pearls in two pseudo terminals. Needs Linux, pyte.
Usage: python3 tests/dive.py ./pearls [net]
One game for each direction of a row and one draw, checked against the rules
as written down again here; about a minute. Screens in d_p_*.txt.
"""
import os,sys,time,random
from players import P,both,wait,has
random.seed(5); net=len(sys.argv)>2
def find(want):
    """Shortest of many random games that ends as wanted: (moves, winner)"""
    best=None
    for t in range(20000 if want!='draw' else 400000):
        h=[0]*7; b={}; m=[]; end=None
        while end is None and (best is None or len(m)<len(best[0]) or want=='draw'):
            c=random.choice([c for c in range(7) if h[c]<6]); w=len(m)%2
            b[c,h[c]]=w; x,y=c,h[c]; h[c]+=1; m.append(c)
            for n,(dx,dy) in dict(row=(1,0),col=(0,1),up=(1,1),down=(1,-1)).items():
                k=1
                for s in(1,-1):
                    i=1
                    while b.get((x+s*i*dx,y+s*i*dy))==w: i+=1; k+=1
                if k>=4: end=(n,w)
            if end is None and len(m)==42: end=('draw',None)
        if end and end[0]==want: best=(m,end[1])
        if best and want=='draw': break
    return best
A,B=P('ALICE',1),P('BOB',0); both[:]=(A,B)
wait(has(A,'O open')); wait(has(B,'O open')); A.snap('title')
A.key('o'); wait(has(B,'1   '))
if net:
    B.key('n'); wait(has(B,'Node:')); B.key('VAX2\r'); wait(has(B,'User:')); B.key('\r'); wait(has(B,'on node')); wait(has(B,'1   '))
B.key('1')
opener,score=B,{A:0,B:0,None:0}
for want in 'row col up down draw'.split():
    moves,w=find(want); two=(opener,B if opener is A else A)
    for n,c in enumerate(moves):
        p,q=two[n%2],two[1-n%2]
        wait(has(p,'YOUR TURN'),what='turn'); assert 'YOUR TURN' not in q.text()
        if n==2: q.key('3 '); p.key('q'); wait(has(p,'Really')); p.key('n'); wait(has(p,'YOUR TURN'))
        if want=='draw' and moves[:n].count(c)<6 and any(moves[:n].count(f)==6 for f in range(7)) and not 'full' in p.text():
            f=[f for f in range(7) if moves[:n].count(f)==6][0]; p.key('%d '%(f+1)); wait(has(p,'lane is full'))
        p.key('%d '%(c+1)); wait(lambda:'YOUR TURN' not in p.text(),what='drop')
        if n==4: time.sleep(.3); p.poll(); q.poll(); q.snap(want+'_fall')
    winner=None if w is None else two[w]; score[winner]+=1
    for p in both:
        wait(has(p,'A draw' if winner is None else 'YOU WIN' if p is winner else 'for the other side'),what='end '+want)
        p.snap(want)
        o=B if p is A else A
        assert 'won %d'%score[p] in p.scr.display[5] and 'won %d'%score[o] in p.scr.display[9] and 'Draws %d'%score[None] in p.text()
        # every pearl in its place: own and other ones by color
        h=[0]*7
        for n,c in enumerate(moves):
            ch=p.scr.display[15-2*h[c]][5+6*c:9+6*c]; h[c]+=1
            assert ch==('/~~\\' if two[n%2] is B else '/##\\'),(want,n,c,ch)
    print(want,len(moves),'pearls ok')
    if want!='draw':
        opener=B if winner is A else A
        A.key('n'); wait(has(B,'another game')); B.key('n'); wait(lambda: 'N new' not in A.text() and 'Waiting' not in A.text())
os.kill(A.pid,9); wait(has(B,'HAS LEFT')); B.snap('left'); B.key(' '); wait(has(B,'O open')); B.key('q'); time.sleep(.4); B.poll()
el=time.time()-A.t0; print('bytes/s',int(A.n/el),int(B.n/el),'tones',len(A.tones),len(B.tones))
