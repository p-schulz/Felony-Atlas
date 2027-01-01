# usage: city.py today|deco  <view> [w h samples]
import sys,json,math,random,time,os
PB=float(os.environ.get('PB','1')); PS=float(os.environ.get('PS','1'))
import bpy
import numpy as np
from mathutils import Vector
import shapely.geometry as G
from shapely.ops import unary_union
mode,view=sys.argv[1],sys.argv[2]; W,H,N=(int(x) for x in (sys.argv[3:6] or (800,450,24)))
import os; S=os.environ['DECO']+'/'
D=json.load(open(S+'st.json'))
VIEWS={'sky':((-640,-470,150),(-60,20,84),46),'fly':((-372,-254,40),(-235,-66,60),66),'street':((-352,-229,5.2),(-214,-36,29),60),'high':((-395,-300,92),(-215,-45,20),52),'front':((-262,-118,2.0),(-300,-88,15),62)}
eye,to,fov=VIEWS[view]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
M={}   # material -> [verts, faces, uvs]
def face(m,ps,uv=None):
    v,f,u=M.setdefault(m,([],[],[])); k=len(v); v.extend(ps); f.append(tuple(range(k,k+len(ps)))); u.extend(uv or [(p[0],p[1]) for p in ps])
def ringof(p): 
    q=G.polygon.orient(p,1.0); c=list(q.exterior.coords)[:-1]; return c
CUR=[1.0,0.0]
def walls(m,c,z0,z1,off=0,base=0):
    m='wall'
    for i,a in enumerate(c):
        b=c[(i+1)%len(c)]; L=math.dist(a,b)
        if L<.05: continue
        face(m,[(a[0],a[1],z0),(b[0],b[1],z0),(b[0],b[1],z1),(a[0],a[1],z1)],[(0,z0),(L,z0),(L,z1),(0,z1)]); X=EX.setdefault(len(M[m][1])-1,(CUR[0],CUR[1],L,z1))
EX={}
def walls_old(m,c,z0,z1,off=0,base=0):
    s=off
    for i,a in enumerate(c):
        b=c[(i+1)%len(c)]; L=math.dist(a,b)
        if L<.05: continue
        n=max(1,round(L/2.6)); k=n*2.6/L      # whole windows per wall
        face(m,[(a[0],a[1],z0),(b[0],b[1],z0),(b[0],b[1],z1),(a[0],a[1],z1)],[(s,z0-base),(s+L*k,z0-base),(s+L*k,z1-base),(s,z1-base)]); s+=round(L*k/2.6)*2.6+26
def lid(m,poly,z):
    import shapely
    for t in shapely.constrained_delaunay_triangles(poly).geoms if hasattr(shapely,'constrained_delaunay_triangles') else []:
        c=list(G.polygon.orient(t,1).exterior.coords)[:3]; face(m,[(x,y,z) for x,y in c])
def prism(m,poly,z0,z1,top=None):
    if poly.is_empty: return
    for p in (poly.geoms if poly.geom_type=='MultiPolygon' else [poly]):
        walls(m,ringof(p),z0,z1); lid(top or m,p,z1)
def box(m,c,t,L,Wd,z0,z1,taper=1):
    n=(-t[1],t[0]); q=lambda a,b,k,z:(c[0]+t[0]*a*k+n[0]*b*k,c[1]+t[1]*a*k+n[1]*b*k,z)
    lo=[q(a,b,1,z0) for a,b in((-L/2,-Wd/2),(L/2,-Wd/2),(L/2,Wd/2),(-L/2,Wd/2))]; hi=[q(a,b,taper,z1) for a,b in((-L/2,-Wd/2),(L/2,-Wd/2),(L/2,Wd/2),(-L/2,Wd/2))]
    for i in range(4): j=(i+1)%4; face(m,[lo[i],lo[j],hi[j],hi[i]])
    face(m,hi); face(m,lo[::-1])
def inset(p,d):
    q=p.buffer(-d,join_style=2,mitre_limit=2)
    if q.geom_type=='MultiPolygon': q=max(q.geoms,key=lambda g:g.area)
    return q
def fronts(c):
    for i,a in enumerate(c):
        b=c[(i+1)%len(c)]; L=math.dist(a,b)
        if L<2.4: continue
        t=((b[0]-a[0])/L,(b[1]-a[1])/L); yield a,t,(t[1],-t[0]),L
def piers(c,z0,z1,step,over,R,gold=.0,wide=.55,deep=.45):
    for a,t,n,L in fronts(c):
        k=max(1,round(L/step))
        for j in range(k+1):
            s=min(max(j*L/k,wide/2),L-wide/2); main=(j%2==0) or k<3
            w=wide*(1.35 if j in(0,k) else 1); d=deep*(1.25 if j in(0,k) else 1)
            p=(a[0]+t[0]*s+n[0]*d/2,a[1]+t[1]*s+n[1]*d/2); top=z1+(over if main else over*.35)
            box('stone2',p,t,w,d,z0,top-.0)
            if main and over>1: box('stone2',p,t,w*.55,d*.6,top,top+over*.45)
            if gold and main: box('gold',(p[0]+n[0]*(d/2+.03),p[1]+n[1]*(d/2+.03)),t,w*.3,.06,z1-over*1.2,top)
def band(p,z,h,d,m='stone2'): prism(m,p.buffer(d,join_style=2),z,z+h)
def portal(c,road,R,h=9):
    best=None
    for a,t,n,L in fronts(c):
        if L<8: continue
        m=(a[0]+t[0]*L/2,a[1]+t[1]*L/2); d=road.distance(G.Point(m[0]+n[0]*3,m[1]+n[1]*3)); 
        if d<30 and (best is None or d<best[0]): best=(d,m,t,n,L)
    if not best: return
    _,m,t,n,L=best
    for k,(w,hh,dd) in enumerate(((7.6,h-2.4,.9),(6.2,h-.9,1.25),(4.8,h+.8,1.6))):
        for s in(-1,1): box('stone2',(m[0]+t[0]*s*w/2+n[0]*dd/2,m[1]+t[1]*s*w/2+n[1]*dd/2),t,.72,dd,0,hh)
        box('stone2',(m[0]+n[0]*dd/2,m[1]+n[1]*dd/2),t,w*.5 if k==2 else w,dd,hh-.9 if k<2 else hh-1.2,hh)
    box('door',(m[0]+n[0]*.35,m[1]+n[1]*.35),t,4.0,.2,.1,h-1.6)
    for j in range(-3,4):
        box('gold',(m[0]+t[0]*j*.62+n[0]*.5,m[1]+t[1]*j*.62+n[1]*.5),t,.1,.1,.1,h-1.7+(.9-abs(j)*.3))
    for s in(-1,1):
        q=(m[0]+t[0]*s*4.7+n[0]*1.1,m[1]+t[1]*s*4.7+n[1]*1.1); box('lampglass',q,t,.3,.3,3.1,4.5,1.25); box('gold',q,t,.42,.42,2.9,3.1); box('gold',q,t,.46,.46,4.5,4.66,.5)
def needle(c,z,h,r,m='copper'):
    box(m,c,(1,0),r*2,r*2,z,z+h*.35,.5); box('gold',c,(1,0),r*.5,r*.5,z+h*.35,z+h,.08)
def blade(p,z,h,t,thick,curve):      # a fin like a knife: one edge upright, the other falling
    n=(-t[1],t[0]); r=math.sqrt(p.area)*.5; c=(p.centroid.x,p.centroid.y); pts=[(-r,0),(r,0)]
    for k in range(9): x=k/8; pts.append((r-2*r*x*(.86), h*(x**(1.9 if curve else 1.0)) if x>0 else 0.01))
    pts.append((-r*.86,h)); pts.append((-r,h*.97))
    q=lambda a,z_,s:(c[0]+t[0]*a+n[0]*s*thick/2,c[1]+t[1]*a+n[1]*s*thick/2,z+z_)
    for sgn in(1,-1):
        f=[q(a,zz,sgn) for a,zz in pts]; f=f if sgn<0 else f[::-1]; face('wall',f,[(r+a,z+zz) for a,zz in (pts if sgn<0 else pts[::-1])]); EX[len(M['wall'][1])-1]=(CUR[0],CUR[1],2*r,z+h)
    for (a,za),(b,zb) in zip(pts,pts[1:]+pts[:1]): face('wall',[q(a,za,-1),q(a,za,1),q(b,zb,1),q(b,zb,-1)],[(0,z+za),(thick,z+za),(thick,z+zb),(0,z+zb)]); EX[len(M['wall'][1])-1]=(CUR[0],CUR[1],thick,z+h)
def scale(p,k): import shapely.affinity as A; return A.scale(p,k,k,origin='centroid')
def obb(p):
    q=p.minimum_rotated_rectangle; c=list(q.exterior.coords); e=sorted(((math.dist(c[i],c[i+1]),i) for i in range(2)),reverse=True)[0]; i=e[1]; L=max(e[0],.1); return q,((c[i+1][0]-c[i][0])/L,(c[i+1][1]-c[i][1])/L)
def block(q,z0,z1):
    walls('wall',ringof(q),z0,z1); lid('roof',q,z1)
NEAR=[False]
def dress(c,z0,z1,st,top=True):
    if NEAR[0]:
        for v in windows_of(c): facade(st,v,z0,z1,None,top)
def deco(b,p,h0,road,R,street=True):
    sty,crw=STYLES[R.randrange(6)]
    if NEAR[0]: CUR[1]=3.0
    area=p.area; CUR[1]=R.random()+(2 if NEAR[0] else 0); big=area>300 and R.random()<(.62 if street else .9) and p.buffer(-7).area>60
    if not big:
        h=max(14,min(h0,26))+R.random()*9; CUR[0]=h; block(p,0,h); dress(ringof(p),6,h,sty)
        q=inset(p,2.2)
        if R.random()<.6 and not q.is_empty and q.area>40: block(q,h,h+3.5)
        if street: portal(ringof(p),road,R,7); shops(ringof(p),road,R)
        return h
    H=max(48,min(200,45+155*R.random()**1.7*min(1,math.sqrt(area)/34))); _c=list(p.minimum_rotated_rectangle.exterior.coords); H=max(30,min(H,6.5*.6*min(math.dist(_c[0],_c[1]),math.dist(_c[1],_c[2])))); CUR[0]=H*1.05
    if street: portal(ringof(p),road,R,10); shops(ringof(p),road,R)
    kind=R.choice(('steps','steps','blade','blade','pyramid','twins','slab','barrel','organ')); z=0; q=p
    zb=min(34,H*R.uniform(.16,.34)); block(q,0,zb); dress(ringof(q),8,zb,sty); z=zb; rect,t=obb(q)
    sh=rect.intersection(q); q2=inset(q,1.5+math.sqrt(area)*.08); q=q2 if not q2.is_empty and q2.area>60 else q
    lim=R.uniform(17,29)
    for _ in range(9):
        if math.sqrt(q.area)<=lim: break
        x=inset(q,2.5)
        if x.is_empty or x.area<160: break
        q=x
    n=R.choice((1,2,2,3))
    for j in range(n):
        z1=zb+(H-zb)*((j+1)/n)**.8; block(q,z,z1); dress(ringof(q),z,z1,sty); z=z1; r=inset(q,1.2+math.sqrt(q.area)*R.uniform(.07,.13))
        if r.is_empty or r.area<50: break
        q=r
    if street and R.random()<.4: arches(ringof(p),zb,R)
    w=math.sqrt(q.area); ce=q.centroid; cc=(ce.x,ce.y)
    if NEAR[0] or R.random()<.5: crown(crw,q,z,t); return H
    if kind=='steps':
        for k in (.82,.6,.4): h=w*.34; block(scale(q,k),z,z+h); z+=h
        needle(cc,z,w*.9,w*.06,'roof2')
    elif kind=='blade': blade(q,z,w*R.uniform(1.0,1.9),t if R.random()<.5 else (-t[0],-t[1]),w*.42,R.random()<.65)
    elif kind=='twins':
        for s_ in(-1,1): box('roof2',(cc[0]+t[0]*w*.24*s_,cc[1]+t[1]*w*.24*s_),t,w*.16,w*.3,z,z+w*(.8+.12*s_)); 
    elif kind=='pyramid':
        h=w*.22; block(scale(q,.84),z,z+h); z+=h; rr,_=obb(scale(q,.96)); c=list(rr.exterior.coords)[:4]; c=ringof(G.Polygon(c)); top=(cc[0],cc[1],z+w*.55)
        for i in range(4): L=math.dist(c[i],c[(i+1)%4]); face('wall',[(*c[i],z),(*c[(i+1)%4],z),top],[(0,z),(L,z),(L/2,z+w*.55)]); EX[len(M['wall'][1])-1]=(CUR[0],CUR[1],L,z+99)
        needle(cc,z+w*.5,w*.5,w*.03,'roof2')
    elif kind=='organ': organ(q,z,w,t)
    elif kind=='barrel':
        for k in range(6): a0=math.sin(k/6*math.pi/2); block(scale(q,math.cos((k+.6)/7*math.pi/2)),z+a0*w*.3,z+math.sin((k+1)/6*math.pi/2)*w*.3)
    return H
def pane(m,a,t,n,s,w,z0,z1,out=.12):
    q=lambda x,z:(a[0]+t[0]*(s+x)+n[0]*out,a[1]+t[1]*(s+x)+n[1]*out,z); pts=[q(-w/2,z0),q(w/2,z0)]+[q(w/2*math.cos(k*math.pi/8),z1-w/2+w/2*math.sin(k*math.pi/8)) for k in range(9)]; face(m,pts)
def arches(c,top,R):
    for a,t,n,L in fronts(c):
        if L<12 or top<15: continue
        k=int((L-3)/5.2)
        for j in range(k):
            s=(j+.5)*L/k; pane('arch',a,t,n,s,3.0,8.5,top-3)
            for e in(-.5,.5): box('dark',(a[0]+t[0]*(s+e)+n[0]*.16,a[1]+t[1]*(s+e)+n[1]*.16),t,.16,.1,8.5,top-3.1)
            for z in range(11,int(top-4),3): box('dark',(a[0]+t[0]*s+n[0]*.16,a[1]+t[1]*s+n[1]*.16),t,3,.1,z,z+.16)
def organ(q,z,w,t):
    n=(-t[1],t[0]); cc=q.centroid
    for sd in(-1,1):
        nn=(n[0]*sd,n[1]*sd); tt=(t[0]*-sd,t[1]*-sd)
        for j in range(5):
            s=(j-2)*w*.17; h=w*(1.25-.2*abs(j-2)); a=(cc.x+nn[0]*w*.16,cc.y+nn[1]*w*.16); pane('dark',a,tt,nn,s,w*.166,z,z+h+w*.02,.05); pane('pipe',a,tt,nn,s,w*.115,z,z+h)
    box('roof2',(cc.x,cc.y),t,w*.95,w*.3,z,z+w*.5)
# ---- ornament: flat shapes laid on walls. s along the wall, z up, o out of it ----
LITE=lambda n: n[0]*KEY[0]+n[1]*KEY[1]>.12
TONED={'trim','span','deep','gold','glass','glas2','rim'}
def tone(m,n): return m+('L' if LITE(n) else 'D') if m in TONED else m
def pl(m,w,pts,o=.08):
    a,t,n,L=w; ar=sum(p[0]*q[1]-q[0]*p[1] for p,q in zip(pts,pts[1:]+pts[:1]))
    if ar<0: pts=pts[::-1]
    face(tone(m,n),[(a[0]+t[0]*s+n[0]*o,a[1]+t[1]*s+n[1]*o,z) for s,z in pts])
def rc(m,w,s0,s1,z0,z1,o=.08): pl(m,w,[(s0,z0),(s1,z0),(s1,z1),(s0,z1)],o)
def br(m,w,s0,s1,z0,z1,d=.5):
    a,t,n,L=w; rc(m,w,s0,s1,z0,z1,d); sd=[(s0,(-t[0],-t[1])),(s1,t)]
    for s,dn in sd:
        p=(a[0]+t[0]*s,a[1]+t[1]*s); q=(p[0]+n[0]*d,p[1]+n[1]*d); f=[(*p,z0),(*q,z0),(*q,z1),(*p,z1)]; face(tone(m,dn),f if dn is t or dn==t else f[::-1])
    p,q=[(a[0]+t[0]*s,a[1]+t[1]*s) for s in(s0,s1)]; face(tone('rim',n),[(*p,z1),(p[0]+n[0]*d,p[1]+n[1]*d,z1),(q[0]+n[0]*d,q[1]+n[1]*d,z1),(*q,z1)])
def ln(m,w,p,q,th,o=.12):
    d=math.dist(p,q) or 1; x,y=-(q[1]-p[1])/d*th/2,(q[0]-p[0])/d*th/2; pl(m,w,[(p[0]+x,p[1]+y),(q[0]+x,q[1]+y),(q[0]-x,q[1]-y),(p[0]-x,p[1]-y)],o)
def chev(m,w,s,wd,z,h,th,o=.14,up=1):       # a folded line
    ln(m,w,(s-wd/2,z if up>0 else z+h),(s,z+h if up>0 else z),th,o); ln(m,w,(s,z+h if up>0 else z),(s+wd/2,z if up>0 else z+h),th,o)
def zig(w,s0,s1,z,h,o=.16,m='trim',bk='deep'):
    rc(bk,w,s0,s1,z,z+h,o-.03); k=max(2,round((s1-s0)/(h*1.1))); d=(s1-s0)/k
    for i in range(k): pl(m,w,[(s0+i*d+d*.08,z+h*.12),(s0+(i+1)*d-d*.08,z+h*.12),(s0+(i+.5)*d,z+h*.88)],o)
def fan(w,s,z,r,rays=9,o=.2,a='gold',b='deep',inner=.24,rimm='trim',lit=None):      # half a sun
    P=lambda q,k:(s+q*math.cos(k),z+q*math.sin(k)); N_=rays*2
    pl(b,w,[P(r,math.pi*i/24) for i in range(25)],o-.05)
    for i in range(rays): k0,k1=math.pi*(i+.16)/rays,math.pi*(i+.84)/rays; pl(lit if lit and i%2==0 else a,w,[P(r*inner*1.25,(k0+k1)/2-.02),P(r*.9,k0),P(r*.9,k1),P(r*inner*1.25,(k0+k1)/2+.02)],o)
    for i in range(24): k0,k1=math.pi*i/24,math.pi*(i+1)/24; pl(rimm,w,[P(r*.95,k0),P(r*1.04,k0),P(r*1.04,k1),P(r*.95,k1)],o+.03)
    pl(a,w,[P(r*inner,math.pi*i/12) for i in range(13)],o+.03)
def stephead(s,wd,z0,z1,st=.3): return [(s-wd/2,z0),(s+wd/2,z0),(s+wd/2,z1-st*2),(s+wd*.32,z1-st*2),(s+wd*.32,z1-st),(s+wd*.16,z1-st),(s+wd*.16,z1),(s-wd*.16,z1),(s-wd*.16,z1-st),(s-wd*.32,z1-st),(s-wd*.32,z1-st*2),(s-wd/2,z1-st*2)]
def pointed(s,wd,z0,z1): return [(s-wd/2,z0),(s+wd/2,z0),(s+wd/2,z1-wd*.9),(s,z1),(s-wd/2,z1-wd*.9)]
def rounded_(s,wd,z0,z1): return [(s-wd/2,z0),(s+wd/2,z0)]+[(s+wd/2*math.cos(k*math.pi/10),z1-wd/2+wd/2*math.sin(k*math.pi/10)) for k in range(11)]
def on(w,i,j,share):
    r=random.Random(int(w[0][0]*7)*31+int(w[0][1]*5)*17+(i//3)*101+(j//3)*7); 
    if r.random()>share*1.5: return False
    return random.Random(int(w[0][0]*3)+i*53+j*97).random()<.68
def glow(w,i,j,share): return 'glow' if on(w,i,j,share) else 'pane'
def facade(st,w,z0,z1,share=None,top=True):
    a,t,n,L=w; lit=LITE(n); share=(.13 if lit else .36) if share is None else share; H=z1-z0; fl=4.0
    if L<4.5 or H<5: return
    if st=='flutes':          # ribs from foot to sky, folded panels between the storeys
        k=max(1,round(L/4.4)); b=L/k
        for i in range(k+1):
            s=min(max(i*b,.55),L-.55); br('trim',w,s-.5,s+.5,z0,z1+(2.6 if i%2==0 else 1.2) if top else z1,.62); rc('deep',w,s-.1,s+.1,z0+.5,z1-.4,.64)
            if top and i%2==0: br('trim',w,s-.28,s+.28,z1+2.6,z1+4.2,.5); rc('gold',w,s-.1,s+.1,z1-3,z1+4,.66)
        for j in range(int(H/fl)):
            for i in range(k):
                s=(i+.5)*b; z=z0+j*fl; wd=b-1.5; rc('span',w,s-wd/2,s+wd/2,z,z+1.35,.1)
                for c in(0,.34): chev('gold' if c else 'trim',w,s,wd*.86,z+.16+c,.62,.13)
                g=glow(w,i,j,share)
                for e in(-1,0,1): q=s+e*wd/3; rc(g,w,q-wd/3*.38,q+wd/3*.38,z+1.55,z+3.75+(.0 if e else .18),.07)
    elif st=='sun':           # pairs below stepped heads, a frieze every fourth storey, a sun under the eaves
        k=max(1,round(L/5)); b=L/k; rf=min(L*.36,7.5) if top and L>11 and H>22 else 0; zt=z1-(rf+2.2 if rf else 2)
        j=0; z=z0
        while z+fl<=zt+.1:
            if j%4==3: zig(w,.3,L-.3,z+.1,1.5); z+=1.9
            for i in range(k):
                s=(i+.5)*b
                for e in(-1,1): pl('trim',w,stephead(s+e*b*.2,b*.34+.3,z+.75,z+3.65,.26),.07); pl(glow(w,i*2,j,share),w,stephead(s+e*b*.2,b*.34,z+.9,z+3.45,.24),.1); rc('dark',w,s+e*b*.2-.05,s+e*b*.2+.05,z+.9,z+3.4,.12)
                rc('deep',w,s-b*.41,s+b*.41,z+.28,z+.62,.07)
            for i in range(k+1): s=min(max(i*b,.2),L-.2); br('trim',w,s-.2,s+.2,z,z+fl,.3)
            z+=fl; j+=1
        if rf: fan(w,L/2,z1-rf-1.5,rf,11,lit='glow'); zig(w,.2,L-.2,z1-1.3,1.2); [ [rc('trim',w,x-.16,x+.16,zt+.3,z1-1.5-q*1.1,.14) for x in (L/2-rf-1-q*.9,L/2+rf+1+q*.9) if .2<x<L-.2] for q in range(int((L/2-rf-1)/.9)+1)]
        else: zig(w,.2,L-.2,z1-1.5,1.3)
    elif st=='glass':         # a wall of panes, each with its own gleam
        k=max(1,round(L/6)); b=L/k; rows=max(1,round(H/4.4)); h=H/rows
        for j in range(rows):
            for i in range(k):
                s=i*b; z=z0+j*h; g=glow(w,i,j,share*.45); q=random.Random(i*7+j*13+int(a[0])).random(); m=g if g=='glow' else 'glass' if q<.5 else 'glas2'; rc(m,w,s+.22,s+b-.22,z+.22,z+h-.22,.06)
                if m!='glow': pl('glas2' if m=='glass' else 'glass',w,[(s+b*.3,z+.22),(s+b*.5,z+.22),(s+b*.86,z+h-.22),(s+b*.66,z+h-.22)],.07)
        for i in range(k+1): s=min(max(i*b,.11),L-.11); br('trim',w,s-.11,s+.11,z0,z1+(.8 if top else 0),.34)
        for j in range(rows+1): rc('trim',w,0,L,z0+j*h-.1,z0+j*h+.1,.2)
        for i in range(k): chev('gold',w,(i+.5)*b,b*.8,z1-h*.8,h*.55,.16,.3)
    elif st=='stream':        # ribbons, three lines of speed, portholes
        k=max(1,round(L/1.9)); b=L/k
        for j in range(int(H/fl)):
            z=z0+j*fl; last=top and z+fl*2>z1
            for q in range(3): rc('trim',w,0,L,z+.22+q*.34,z+.36+q*.34,.16)
            if last:
                kk=max(1,round(L/3.4))
                for i in range(kk): s=(i+.5)*L/kk; pl('trim',w,[(s+1.0*math.cos(x*math.pi/9),z+2.5+1.0*math.sin(x*math.pi/9)) for x in range(18)],.1); pl(glow(w,i,j,.6),w,[(s+.78*math.cos(x*math.pi/9),z+2.5+.78*math.sin(x*math.pi/9)) for x in range(18)],.14)
                continue
            rc('deep',w,0,L,z+1.5,z+3.6,.05)
            for i in range(k): rc(glow(w,i,j,share),w,i*b+.09,(i+1)*b-.09,z+1.62,z+3.48,.09)
        if L>7: 
            for e in(-.8,0,.8): br('trim',w,L/2+e-.14,L/2+e+.14,z0,z1+(3-abs(e)*1.6 if top else 0),.8)
    elif st=='arches':        # halls: windows of three storeys with a round head
        k=max(1,round(L/5.4)); b=L/k; unit=14.0; rows=max(1,int((H-1)/unit)); u=(H-1)/rows
        for r in range(rows):
            z=z0+r*u
            for i in range(k):
                s=(i+.5)*b; wd=b-2.3; g='arch' if on(w,i,r*3,.55 if lit else .8) else 'pane'
                pl('trim',w,rounded_(s,wd+.7,z+1.1,z+u-1.2),.08); pl('deep',w,rounded_(s,wd+.3,z+1.25,z+u-1.4),.1); pl(g,w,rounded_(s,wd,z+1.4,z+u-1.55),.12)
                for e in(-.25,0,.25): rc('dark',w,s+e*wd-.06,s+e*wd+.06,z+1.4,z+u-1.6-wd*(.07 if e==0 else .15),.15)
                for q in range(1,int((u-3)/1.9)): rc('dark',w,s-wd/2,s+wd/2,z+1.4+q*1.9,z+1.5+q*1.9,.15)
                for q in range(3): rc('span',w,s-wd*(.5-.13*q),s+wd*(.5-.13*q),z+.15+q*.28,z+.36+q*.28,.13)
            zig(w,.2,L-.2,z+u-.85,.7)
        for i in range(k+1):
            s=min(max(i*b,.5),L-.5)
            for e in(-.34,0,.34): br('trim',w,s+e-.1,s+e+.1,z0,z1+(1.8 if e==0 and top else 0),.5)
    else:                     # 'fold': slots with pointed heads, great chevrons over the whole wall
        k=max(1,round(L/3)); b=L/k
        for j in range(int((H-.5)/8)):
            z=z0+j*8
            for i in range(k): s=(i+.5)*b; pl('deep',w,pointed(s,b*.62,z+.7,z+7.5),.06); pl(glow(w,i,j*2,share),w,pointed(s,b*.42,z+1,z+7.0),.1); [rc('dark',w,s-b*.3,s+b*.3,z+q,z+q+.55,.13) for q in(2.6,4.6)]
        for c in range(int(H/16)+1):
            z=z1-9-c*16
            if z>z0+2:
                for q in range(3): chev('trim' if q!=1 else 'gold',w,L/2,L*.94,z+q*.75,min(6,L*.28),.34-.06*q,.2+.02*q,1)
        for s in(.3,L-.3): br('trim',w,s-.3,s+.3,z0,z1+(1.5 if top else 0),.45)
def gate(w,h,wd=7.5):         # a way in: frames that step back, a sun over the door
    a,t,n,L=w; s=L/2; wd=min(wd,L*.5)
    for q in range(4): d=1.9-.42*q; x=wd/2+1.5-q*.5; hh=h+2.2-q*1.0; [br('trim',w,s+e*x-.27,s+e*x+.27,0,hh,d) for e in(-1,1)]; br('trim',w,s-x,s+x,hh-.55,hh,d)
    rc('door',w,s-wd/2+.3,s+wd/2-.3,.1,h-wd*.5,.35); fan(w,s,h-wd*.5,wd/2-.5,9,.5,lit='glow',b='dark')
    for e in(-3,-2,-1,0,1,2,3): rc('goldL' if abs(e)%2 else 'dark',w,s+e*wd*.12-.07,s+e*wd*.12+.07,.1,h-wd*.5,.45)
    for e in(-1,1): x=s+e*(wd/2+2.5); br('dark',w,x-.35,x+.35,3.0,3.4,.9); pl('glow',w,[(x-.3,3.4),(x+.3,3.4),(x+.5,5),(x,5.9),(x-.5,5)],.7); rc('dark',w,x-.04,x+.04,3.4,5.8,.72)
def windows_of(c): return [(a,t,n,L) for a,t,n,L in fronts(c)]
def mast(c,z,h,r):
    box('roof2',c,(1,0),r*2,r*2,z,z+h*.25,.6); box('goldL',c,(1,0),r*.7,r*.7,z+h*.25,z+h,.1)
    for k in(.3,.42,.54): box('goldL',c,(1,0),r*(2.6-3*k),r*(2.6-3*k),z+h*k,z+h*k+r*.22)
def crown(kind,q,z,t):
    w=math.sqrt(q.area); ce=q.centroid; cc=(ce.x,ce.y)
    CUR[1]=CUR[1]%1+2
    if kind=='steps':
        for k in(.84,.64,.44):
            h=w*.30; s=scale(q,k); block(s,z,z+h)
            for v in windows_of(ringof(s)):
                kk=max(1,round(v[3]/1.9)); [pl('glow',v,pointed((i+.5)*v[3]/kk,v[3]/kk*.42,z+.5,z+h-.5),.1) for i in range(kk)]; [br('trim',v,i*v[3]/kk-.14 if i else 0,i*v[3]/kk+.14 if i<kk else v[3],z,z+h+.9,.3) for i in range(kk+1)]
            z+=h
        mast(cc,z,w*.9,w*.06)
    elif kind=='sun':
        s=scale(q,.9); h=w*.62; block(s,z,z+w*.2)
        for v in windows_of(ringof(s)):
            if v[3]<5: continue
            fan(v,v[3]/2,z+w*.14,v[3]*.46,13,.1,lit='glow'); 
        block(scale(q,.5),z,z+h*.9); mast(cc,z+h*.9,w*1.0,w*.07)
    elif kind=='blade':
        blade(q,z,w*1.55,t,w*.4,True); n=(t[1],-t[0])
        for sg in(1,-1):
            nn=(n[0]*sg,n[1]*sg); tt=(-nn[1],nn[0]); a=(cc[0]-tt[0]*w*.5+nn[0]*w*.2,cc[1]-tt[1]*w*.5+nn[1]*w*.2); v=(a,tt,nn,w)
            for k in range(1,7): x=k/7; real=x if tt[0]*t[0]+tt[1]*t[1]>0 else 1-x; hh=w*1.55*((1-real)**1.9)*.93; rc('trim',v,x*w-.16,x*w+.16,z,z+max(.3,hh),.05)
    elif kind=='barrel':
        for k in range(7): 
            s=scale(q,math.cos((k+.35)/7.4*math.pi/2)); z0,z1=z+math.sin(k/7*math.pi/2)*w*.5,z+math.sin((k+1)/7*math.pi/2)*w*.5; block(s,z0,z1)
            for v in windows_of(ringof(s)): 
                if v[3]>1.5: kk=max(1,round(v[3]/2.4)); [br('trim',v,(i+.5)*v[3]/kk-.12,(i+.5)*v[3]/kk+.12,z0,z1,.25) for i in range(kk)]
        mast(cc,z+w*.5,w*1.0,w*.07)
    elif kind=='organ': organ(q,z,w*1.05,t)
    else:                     # 'fans': tiers of pointed shields with slits of light
        for k in range(4):
            s=scale(q,.92-.2*k); r=ringof(s); hh=w*.36
            for v in windows_of(r):
                L=v[3]
                if L<2.5: continue
                pl('trim',v,pointed(L/2,L*1.0,z-.5,z+hh*1.5),.0+.05); pl('deep',v,pointed(L/2,L*.86,z-.5,z+hh*1.5-L*.12),.1)
                for e in range(-2,3): g=abs(e); x=L/2+e*L*.155; pl('glow',v,[(x-L*.045,z+.3),(x+L*.045,z+.3),(x+e*L*.012,z+hh*(1.12-.22*g))],.15)
            block(s,z-.5,z+hh*.5); z+=hh*.72
        mast(cc,z,w*.9,w*.05)
STYLES=[('flutes','steps'),('sun','sun'),('glass','blade'),('stream','barrel'),('arches','organ'),('fold','fans')]
def shops(c,road,R):
    for a,t,n,L in fronts(c):
        m=G.Point(a[0]+t[0]*L/2+n[0]*3,a[1]+t[1]*L/2+n[1]*3)
        if road.distance(m)>28 or L<5: continue
        k=max(1,int(L/5.2))
        for j in range(k):
            s=(j+.5)*L/k; p=(a[0]+t[0]*s+n[0]*.1,a[1]+t[1]*s+n[1]*.1)
            lit='shop' if R.random()<.55 else 'dark'; wd=L/k-1.3; np_=max(2,round(wd/1.1))
            box('dark',p,t,wd+.2,.1,.6,3.9)
            for i in range(np_):
                q=(p[0]+t[0]*(i+.5-np_/2)*wd/np_+n[0]*.06,p[1]+t[1]*(i+.5-np_/2)*wd/np_+n[1]*.06); box(lit,q,t,wd/np_-.13,.1,.95,2.95); box(lit if i%2 else 'dark',q,t,wd/np_-.13,.1,3.08,3.7)
            box('gold',(p[0]+n[0]*.1,p[1]+n[1]*.1),t,wd+.3,.14,3.88,4.02)
            if R.random()<.35: box('dark',(p[0]+n[0]*.8,p[1]+n[1]*.8),t,L/k-.8,1.6,3.55,3.8)
            if R.random()<.16: 
                col=R.choice(('neonr','neonr','neonw')); o=(p[0]+t[0]*(L/k/2)+n[0]*1.2,p[1]+t[1]*(L/k/2)+n[1]*1.2); hh=R.uniform(4,9)
                box('dark',o,n,1.5,.34,6,6+hh)
                for i in range(int(hh/1.15)): box(col,o,n,.85,.42,6.35+i*1.15,7.15+i*1.15)
                for e in(-.68,.68): box(col,(o[0]+n[0]*e,o[1]+n[1]*e),n,.07,.4,6.1,5.9+hh)
def today(b,p,h0,road,R):
    c=ringof(p); walls('old%d'%R.randrange(3),c,0,h0,off=R.randrange(40)*26); lid('roof',p,h0); shops(c,road,R)
axis=Vector(to)-Vector(eye); axis.z=0; axis.normalize(); KEY=tuple(Vector((-axis.y*.97-axis.x*.22,axis.x*.97-axis.y*.22,0)).normalized())
road=unary_union([G.LineString(r['p']) for r in D['r'] if not r['t'] and len(r['p'])>1])
E=G.Point(eye[:2]); axis=Vector(to)-Vector(eye); axis.z=0; axis.normalize()
done=set(); n=0; taken=[]
for b in D['b']:
    if b['id'] in done: continue
    done.add(b['id'])
    try: p=G.Polygon(b['p']).buffer(0)
    except Exception: continue
    if p.is_empty or p.area<25: continue
    if p.geom_type=='MultiPolygon': p=max(p.geoms,key=lambda g:g.area)
    p=G.Polygon(p.exterior).simplify(.5); c=p.centroid; v=Vector((c.x-E.x,c.y-E.y,0)); d=v.length
    if view=='fly': d=c.distance(G.LineString([(-372,-254),(-150,40)])); v=axis.copy()
    if d>(1050 if view=='sky' else 640) or (d>70 and v.normalized().dot(axis)<.35) or (view!='fly' and p.contains(E)): continue
    if any(t.intersection(p).area>.3*min(p.area,t.area) for t in taken if t.distance(p)<.1): continue
    taken.append(p); t=b['t']; R=random.Random(b['id']*7+3)
    try: h=float(t.get('height','').replace('m',''))
    except Exception: 
        try: h=float(t['building:levels'])*3.4+2
        except Exception: h=17
    if view=='sky' and d<330: 
        if d<300 and v.normalized().dot(axis)<.962 and p.area<1900: CUR[:]=[4000.0,.9]; hh=92+R.random()*34 if p.area>260 else 20; block(p,0,hh*.86); qq=inset(p,4); (block(qq,hh*.86,hh) if not qq.is_empty and qq.area>30 else None)
        else: CUR[1]=R.random(); CUR[0]=40; block(p,0,18+R.random()*14)
    else: NEAR[0]=d<(430 if view=='sky' else 260); (deco if mode=='deco' else today)(b,p,h,road,R); NEAR[0]=False
    n+=1
if mode=='deco':          # the city beyond the map: blocks nobody will ever reach
    R=random.Random(11)
    for i in range(520 if view=='sky' else 220):
        d=R.uniform(1050 if view=='sky' else 620,2600); a=math.atan2(axis.y,axis.x)+R.uniform(-.75,.75); c=(E.x+d*math.cos(a),E.y+d*math.sin(a)); w=R.uniform(20,44); r=.35+R.choice((0,.0,.3)); q=G.box(c[0]-w/2,c[1]-w*.35,c[0]+w/2,c[1]+w*.35)
        import shapely.affinity as AF; q=AF.rotate(q,math.degrees(r)); RR=random.Random(i*13+1); deco(None,q,20,road,RR,False)
print('houses',n,'faces',sum(len(m[1]) for m in M.values()))
face('ground',[(-3000,-3000,0),(3000,-3000,0),(3000,3000,0),(-3000,3000,0)])
# pavements: everything beyond 11 m of a main street
walk=unary_union([G.LineString(r['p']).buffer(8.6 if r['k']=='primary' else 4.2) for r in D['r'] if not r['t'] and len(r['p'])>1]).intersection(E.buffer(520))
pav=E.buffer(420).difference(walk).simplify(.15)
for q in (pav.geoms if pav.geom_type=='MultiPolygon' else [pav]):
    if q.area<20: continue
    lid('pave',q,.16)
    for ring in [q.exterior]+list(q.interiors):
        c=list(ring.coords)
        for a,b in zip(c,c[1:]): face('kerb',[(a[0],a[1],0),(b[0],b[1],0),(b[0],b[1],.16),(a[0],a[1],.16)])
# street lamps: pairs of globes
main=[G.LineString(r['p']) for r in D['r'] if r['k']=='primary' and not r['t']]
lampat=[]
for l in main:
    for s in np.arange(6,l.length,24):
        p=l.interpolate(s); q=l.interpolate(min(l.length,s+1)); 
        if p.distance(E)>420: continue
        t=Vector((q.x-p.x,q.y-p.y)); 
        if t.length<.1: continue
        t.normalize(); o=(p.x+t.y*7.0,p.y-t.x*7.0)
        if any(math.dist(o,x)<14 for x in lampat) or any(tk.contains(G.Point(o)) for tk in taken) or math.dist(o,eye[:2])<24: continue
        if min(m.distance(G.Point(o)) for m in main)<5: continue
        lampat.append(o); tt=(t.x,t.y)
        box('dark',o,tt,.5,.5,0,.9,.6); box('dark',o,tt,.2,.2,.9,5.6)
        if mode=='deco':
            box('dark',o,tt,1.7,.12,5.3,5.5); 
            for e in(-.8,.8): box('lampglass',(o[0]+tt[0]*e,o[1]+tt[1]*e),tt,.42,.42,5.5,6.25,1.3); box('dark',(o[0]+tt[0]*e,o[1]+tt[1]*e),tt,.6,.6,6.25,6.45,.3)
        else: box('lampglass',o,tt,.5,.5,5.6,5.9)
# cars, if there are any yet
def nodes(m): 
    m.use_nodes=True; nt=m.node_tree; return nt,nt.nodes['Principled BSDF']
def mat(name,rgb,rough=.7,metal=0,emit=None,es=1):
    m=bpy.data.materials.new(name); nt,b=nodes(m); b.inputs['Base Color'].default_value=(*rgb,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if emit: b.inputs['Emission Color'].default_value=(*emit,1); b.inputs['Emission Strength'].default_value=es
    return m
def windows(name,rgb,win=(1.35,2.1),cell=(2.6,3.5),share=.2,warm=(1,.5,.19),es=1.15,rough=.75):
    m=mat(name,rgb,rough); nt,b=nodes(m); L=nt.links; A=nt.nodes.new
    def math_(op,a,c=None,d=None):
        q=A('ShaderNodeMath'); q.operation=op
        for i,x in enumerate((a,c,d)):
            if x is None: continue
            if isinstance(x,(int,float)): q.inputs[i].default_value=x
            else: L.new(x,q.inputs[i])
        return q.outputs[0]
    uv=A('ShaderNodeUVMap'); uv.uv_map='UVMap'; sp=A('ShaderNodeSeparateXYZ'); L.new(uv.outputs[0],sp.inputs[0]); u,v=sp.outputs[0],sp.outputs[1]
    cu,cv=math_('DIVIDE',u,cell[0]),math_('DIVIDE',v,cell[1]); fu,fv=math_('FRACT',cu),math_('FRACT',cv)
    inn=lambda f,w,c: math_('LESS_THAN',math_('ABSOLUTE',math_('SUBTRACT',f,.5)),w/c/2)
    mask=math_('MULTIPLY',math_('MULTIPLY',inn(fu,win[0],cell[0]),inn(fv,win[1],cell[1])),math_('GREATER_THAN',v,4.6))
    bar=math_('GREATER_THAN',math_('ABSOLUTE',math_('SUBTRACT',fu,.5)),.022); mask2=math_('MULTIPLY',mask,bar)
    cb=A('ShaderNodeCombineXYZ'); L.new(math_('FLOOR',cu),cb.inputs[0]); L.new(math_('FLOOR',cv),cb.inputs[1]); wn=A('ShaderNodeTexWhiteNoise'); wn.noise_dimensions='2D'; L.new(cb.outputs[0],wn.inputs['Vector'])
    lit=math_('MULTIPLY',mask2,math_('LESS_THAN',wn.outputs[0],share)); sc_=A('ShaderNodeSeparateColor'); L.new(wn.outputs[1],sc_.inputs[0])
    L.new(math_('MULTIPLY',lit,math_('MULTIPLY_ADD',sc_.outputs[1],es,.35)),b.inputs['Emission Strength']); b.inputs['Emission Color'].default_value=(*warm,1)
    mx=A('ShaderNodeMix'); mx.data_type='RGBA'; L.new(mask,mx.inputs[0]); mx.inputs[6].default_value=(*rgb,1); mx.inputs[7].default_value=(.008,.009,.012,1)
    spn=math_('MULTIPLY',inn(fu,win[0]+.3,cell[0]),math_('SUBTRACT',1,mask)); mx2=A('ShaderNodeMix'); mx2.data_type='RGBA'; L.new(math_('MULTIPLY',spn,.55),mx2.inputs[0]); L.new(mx.outputs[2],mx2.inputs[6]); mx2.inputs[7].default_value=tuple(x*.3 for x in rgb)+(1,); L.new(mx2.outputs[2],b.inputs['Base Color'])
    L.new(math_('MULTIPLY_ADD',mask,-.6,rough),b.inputs['Roughness']); return m

def painted(name,roof=False):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); A=nt.nodes.new; L=nt.links
    def n(op,a,c=None,d=None,cl=False):
        q=A('ShaderNodeMath'); q.operation=op; q.use_clamp=cl
        for i,x in enumerate((a,c,d)):
            if x is None: continue
            if isinstance(x,(int,float)): q.inputs[i].default_value=x
            else: L.new(x,q.inputs[i])
        return q.outputs[0]
    def mix(f,a,b):
        q=A('ShaderNodeMix'); q.data_type='RGBA'; 
        for i,x in((0,f),(6,a),(7,b)):
            if isinstance(x,tuple): q.inputs[i].default_value=(*x,1)
            elif isinstance(x,(int,float)): q.inputs[i].default_value=x
            else: L.new(x,q.inputs[i])
        return q.outputs[2]
    def ramp(f,cols):
        q=A('ShaderNodeValToRGB'); L.new(f,q.inputs[0]); e=q.color_ramp.elements
        while len(e)<len(cols): e.new(.5)
        for i,(p,c) in enumerate(cols): e[i].position=p; e[i].color=(*[x**2.2 for x in c],1)
        return q.outputs[0]
    uv=A('ShaderNodeUVMap'); uv.uv_map='UVMap'; x=A('ShaderNodeSeparateXYZ'); L.new(uv.outputs[0],x.inputs[0]); u,v=x.outputs[0],x.outputs[1]
    w2=A('ShaderNodeUVMap'); w2.uv_map='HS'; y=A('ShaderNodeSeparateXYZ'); L.new(w2.outputs[0],y.inputs[0]); hh,seed=y.outputs[0],n('FRACT',y.outputs[1]); bare=n('LESS_THAN',y.outputs[1],1.5)
    w3=A('ShaderNodeUVMap'); w3.uv_map='LT'; q=A('ShaderNodeSeparateXYZ'); L.new(w3.outputs[0],q.inputs[0]); wl,tp=q.outputs[0],q.outputs[1]
    g=A('ShaderNodeNewGeometry'); dp=A('ShaderNodeVectorMath'); dp.operation='DOT_PRODUCT'; L.new(g.outputs['True Normal'],dp.inputs[0]); dp.inputs[1].default_value=KEY; lit=n('GREATER_THAN',dp.outputs['Value'],.12); soft=n('MULTIPLY_ADD',dp.outputs['Value'],.45,.6,True)
    cd=A('ShaderNodeCameraData'); D=cd.outputs['View Distance']
    t=n('DIVIDE',v,n('MAXIMUM',hh,70),cl=True); nz=A('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=.06; nz.inputs['Detail'].default_value=5; L.new(g.outputs['Position'],nz.inputs['Vector']); t2=n('ADD',t,n('MULTIPLY_ADD',nz.outputs[0],.5,-.25),cl=True)
    blue=ramp(t2,[(0,(.60,.58,.74)),(.22,(.40,.40,.64)),(.6,(.19,.19,.42)),(1,(.09,.085,.20))]); mauve=ramp(t2,[(0,(.80,.64,.68)),(.25,(.58,.42,.54)),(.65,(.30,.20,.34)),(1,(.15,.09,.17))]); steel=ramp(t2,[(0,(.50,.52,.62)),(.3,(.30,.32,.43)),(1,(.09,.095,.16))])
    col=mix(n('GREATER_THAN',seed,.42),blue,mauve); col=mix(n('GREATER_THAN',seed,.78),col,steel)
    rib=n('MULTIPLY_ADD',seed,1.3,1.5); rs=n('LESS_THAN',n('FRACT',n('DIVIDE',u,rib)),.46); far=n('SUBTRACT',1,n('DIVIDE',D,1500),cl=True); col=mix(n('MULTIPLY',rs,n('MULTIPLY',far,.8)),col,mix(.62,col,(.015,.012,.04)))
    col=mix(n('SUBTRACT',1,soft),col,(.02,.018,.05))
    hs=A('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value=PS; hs.inputs['Value'].default_value=PB; L.new(col,hs.inputs['Color']); col=hs.outputs[0]
    dark=mix(n('MULTIPLY',t,.6),(.006,.005,.013),(.002,.002,.005)); dark=mix(n('MULTIPLY',rs,.5),dark,(.004,.003,.007)); c=mix(lit,dark,col)
    # windows: pairs, in clusters, mostly on the dark side
    cw,ch=3.4,4.0; iu,iv=n('FLOOR',n('DIVIDE',u,cw)),n('FLOOR',n('DIVIDE',v,ch)); fu,fv=n('FRACT',n('DIVIDE',u,cw)),n('FRACT',n('DIVIDE',v,ch)); bars=n('GREATER_THAN',seed,.7)
    pair=n('LESS_THAN',n('ABSOLUTE',n('SUBTRACT',n('ABSOLUTE',n('SUBTRACT',fu,.5)),.17)),.115); tall=n('LESS_THAN',n('ABSOLUTE',n('SUBTRACT',fv,.5)),n('MULTIPLY_ADD',bars,.14,.24)); shp=n('MULTIPLY',pair,tall)
    def rnd(a,b,s):
        k=A('ShaderNodeCombineXYZ'); L.new(a,k.inputs[0]); L.new(b,k.inputs[1]); L.new(n('FLOOR',n('MULTIPLY_ADD',seed,97.0,s)),k.inputs[2]); w=A('ShaderNodeTexWhiteNoise'); L.new(k.outputs[0],w.inputs[0]); return w.outputs[0]
    slot=n('MULTIPLY',n('MULTIPLY',shp,n('MULTIPLY',bare,n('GREATER_THAN',v,8.0))),n('SUBTRACT',1,n('DIVIDE',D,420),cl=True))
    clus=n('LESS_THAN',rnd(n('FLOOR',n('DIVIDE',iu,3)),n('FLOOR',n('DIVIDE',iv,4)),3.),n('MULTIPLY_ADD',lit,-.24,.34)); on=n('MULTIPLY',clus,n('LESS_THAN',rnd(iu,iv,9.),.72)); inside=n('MULTIPLY',n('MULTIPLY',bare,n('GREATER_THAN',v,8.0)),n('LESS_THAN',n('ADD',n('MULTIPLY',n('ADD',iv,1),ch),.6),tp)); edge=n('MULTIPLY',n('GREATER_THAN',u,.9),n('LESS_THAN',u,n('SUBTRACT',wl,.9)))
    win=n('MULTIPLY',n('MULTIPLY',shp,on),n('MULTIPLY',inside,edge))
    c=mix(n('MULTIPLY',n('MULTIPLY',slot,n('MULTIPLY',edge,n('LESS_THAN',n('ADD',n('MULTIPLY',n('ADD',iv,1),ch),.6),tp))),.82),c,(.010,.010,.028)); c=mix(n('MULTIPLY',win,n('SUBTRACT',1,n('DIVIDE',D,2600),cl=True)),c,(1.0,.58,.34))
    # every edge towards the light is a line
    wd=n('MULTIPLY_ADD',D,.0011,.05); nearr=n('MAXIMUM',n('MAXIMUM',n('LESS_THAN',u,wd),n('GREATER_THAN',u,n('SUBTRACT',wl,wd))),n('GREATER_THAN',v,n('SUBTRACT',tp,wd))); c=mix(n('MULTIPLY',nearr,n('MULTIPLY',far,n('MULTIPLY_ADD',lit,.35,.35))),c,tuple(x*(.06+.94*PB) for x in (.22,.20,.52)))
    e=A('ShaderNodeEmission'); o=A('ShaderNodeOutputMaterial'); L.new(c,e.inputs[0]); L.new(e.outputs[0],o.inputs[0]); return m
KEY_=tuple(Vector((-axis.y*.97-axis.x*.22,axis.x*.97-axis.y*.22,0)).normalized())
def flat(n,rgb,es=1): 
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); e=nt.nodes.new('ShaderNodeEmission'); o=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(e.outputs[0],o.inputs[0]); e.inputs[0].default_value=(*rgb,1); e.inputs[1].default_value=es; return m
ms={'wall':painted('wall'),'roof':flat('roof',(.007,.006,.014)),'roof2':flat('roof2',(.012,.010,.022)),'stone2':mat('stone2',(.15,.13,.2),.8),'gold':flat('gold',(.42,.19,.05)),'copper':flat('copper',(.03,.05,.06)),'dark':flat('dark',(.004,.004,.007)),'door':flat('door',(.35,.13,.03)),
 'lampglass':mat('lampglass',(1,.8,.5),.5,0,(1,.62,.28),9),'lantern':flat('lantern',(1,.5,.2)),'shop':flat('shop',(1,.52,.19),.8),'neonr':flat('neonr',(1,.03,.02),1.3),'neonw':flat('neonw',(1,.62,.3),1.1),**{k+x:flat(k+x,tuple(v*(PB*.94+.06)*(1 if x=='L' else .34)*q for v,q in zip(c,(1,1,1) if x=='L' else (.7,.7,1)))) for k,c in dict(trim=(.44,.40,.62),span=(.17,.15,.30),deep=(.045,.04,.10),gold=(.62,.36,.20),glass=(.15,.20,.36),glas2=(.24,.30,.48),rim=(.55,.52,.80)).items() for x in 'LD'},'glow':flat('glow',(1,.58,.34)),'pane':flat('pane',(.006,.006,.016)),'arch':flat('arch',(.20,.42,.95),.8),'pipe':flat('pipe',(.95,.42,.26),.8),'pave':mat('pave',(.05,.045,.075),.6),'kerb':flat('kerb',(.05,.045,.10)),'ground':mat('ground',(.022,.02,.034),.3)}
for k,(v,f,u) in M.items():
    me=bpy.data.meshes.new(k); me.from_pydata(v,[],f); uv=me.uv_layers.new(name='UVMap'); uv.data.foreach_set('uv',np.array(u,dtype=np.float32).ravel()); me.materials.append(ms[k])
    if k=='wall':
        hs=me.uv_layers.new(name='HS'); lt=me.uv_layers.new(name='LT'); A1=[];A2=[]
        for i,q in enumerate(f): e=EX[i]; A1+=[e[0],e[1]]*len(q); A2+=[e[2],e[3]]*len(q)
        hs.data.foreach_set('uv',np.array(A1,np.float32)); lt.data.foreach_set('uv',np.array(A2,np.float32))
    o=bpy.data.objects.new(k,me); sc.collection.objects.link(o)
if view not in('high','sky') and mode=='deco':
    import os
    if os.path.exists(S+'cars.blend'):
        with bpy.data.libraries.load(S+'cars.blend') as (a,b): b.collections=[c for c in a.collections if c.startswith('car_')]
        cs={c.name:c for c in b.collections}; ln=sorted(main,key=lambda l:l.distance(E))[:8]; R=random.Random(5); put=[]
        for l in main:
            s=R.uniform(4,14)
            while s<l.length-4:
                p=l.interpolate(s); q=l.interpolate(s+1); s+=R.uniform(13,30); d=p.distance(E)
                if d<11 or d>300 or any(math.dist((p.x,p.y),x)<8 for x in put): continue
                put.append((p.x,p.y)); o=bpy.data.objects.new('i',None); o.instance_type='COLLECTION'; o.instance_collection=cs[R.choice(sorted(cs))]; o.location=(p.x,p.y,0); o.rotation_euler=(0,0,math.atan2(q.y-p.y,q.x-p.x)); sc.collection.objects.link(o)
        print('cars',len(put))
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(.06,.045,.11,1) if mode=='deco' else (.05,.07,.12,1); bg.inputs[1].default_value=.55
def light(t,e,col,rot,ang=.1):
    l=bpy.data.lights.new('l',t); l.energy=e; l.color=col; l.angle=ang; o=bpy.data.objects.new('l',l); o.rotation_euler=rot; sc.collection.objects.link(o)
yaw=math.atan2(axis.y,axis.x)-math.pi/2
light('SUN',1.2 if mode=='deco' else .6,(.62,.5,1) if mode=='deco' else (.6,.7,1),(math.radians(68),0,yaw+math.radians(128)))
light('SUN',.3,(.5,.4,.9),(math.radians(50),0,yaw-math.radians(70)))
cam=bpy.data.cameras.new('c'); cam.angle=math.radians(fov); cam.clip_end=4000; co=bpy.data.objects.new('c',cam); co.location=eye; co.rotation_euler=(Vector(to)-Vector(eye)).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(co); sc.camera=co
FLY=view=='fly'
if FLY:
    for k,c in(('ground',(.004,.003,.006)),('pave',(.008,.007,.014)),('stone2',(.010,.008,.016)),('lampglass',(1,.55,.25))): o=bpy.data.objects.get(k); o.data.materials[0]=flat(k+'f',c)
    nt=w.node_tree; A=nt.nodes.new; tc=A('ShaderNodeTexCoord'); mp=A('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1.3,1.3,5); no=A('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=2.4; no.inputs['Detail'].default_value=5; cr=A('ShaderNodeValToRGB'); e=cr.color_ramp.elements; e[0].position=.34; e[0].color=(.006,.001,.003,1); e[1].position=.72; e[1].color=(.13,.008,.006,1); k=nt.links.new; k(tc.outputs['Generated'],mp.inputs[0]); k(mp.outputs[0],no.inputs['Vector']); k(no.outputs[0],cr.inputs[0]); k(cr.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=1
sc.render.engine='CYCLES'; cy=sc.cycles; cy.samples=N; cy.use_denoising=True; cy.max_bounces=4; cy.diffuse_bounces=2; cy.glossy_bounces=2; cy.sample_clamp_indirect=3; cy.use_light_tree=True
sc.render.resolution_x=W; sc.render.resolution_y=H; sc.view_settings.view_transform='Standard'; sc.render.film_transparent=True
sc.render.image_settings.file_format='OPEN_EXR'; sc.render.image_settings.color_depth='16'; sc.render.threads_mode='FIXED'; sc.render.threads=4
if FLY:
    from mathutils import Matrix
    cy.use_denoising=False; cy.max_bounces=0; sc.render.film_transparent=False; sc.render.image_settings.media_type='IMAGE' if hasattr(sc.render.image_settings,'media_type') else None; sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_depth='8'; sc.render.use_persistent_data=True
    P0=Vector((-372,-254,0)); P1=Vector((-235,-66,0)); F=int(os.environ.get('F','144')); ids=eval(os.environ.get('IDS','range(F)')); u=(P1-P0).normalized(); sd=Vector((u.y,-u.x,0))
    for i in ids:
        q=i/(F-1); e=q*q*(3-2*q); e=.35*q+.65*e; ps=P0.lerp(P1,e)+sd*(11.5*math.cos(q*3.3)); ps.z=17+36*e+4*math.sin(q*5); dr=(u+sd*(-.30*math.cos(q*3.3))+Vector((0,0,.16-.22*q))).normalized(); rot=dr.to_track_quat('-Z','Y').to_matrix()@Matrix.Rotation(math.radians(-24+46*e),3,'Z'); co.location=ps; co.rotation_euler=rot.to_euler(); cam.angle=math.radians(70)
        sc.render.filepath=S+'fly/%04d.png'%i; bpy.ops.render.render(write_still=True)
    sys.exit()
t=time.time(); sc.render.filepath=S+f'p{os.environ.get("TAG","")}-{mode}-{view}.exr'; bpy.ops.render.render(write_still=True); print('render',time.time()-t)
# distance: one sample, all glowing by how far
m=bpy.data.materials.new('z'); m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); e=nt.nodes.new('ShaderNodeEmission'); c=nt.nodes.new('ShaderNodeCameraData'); dv=nt.nodes.new('ShaderNodeMath'); dv.operation='DIVIDE'; dv.inputs[1].default_value=1000; geo=nt.nodes.new('ShaderNodeNewGeometry'); sx=nt.nodes.new('ShaderNodeSeparateXYZ'); d2=nt.nodes.new('ShaderNodeMath'); d2.operation='DIVIDE'; d2.inputs[1].default_value=200; cb=nt.nodes.new('ShaderNodeCombineColor'); o=nt.nodes.new('ShaderNodeOutputMaterial'); k=nt.links.new
k(c.outputs['View Distance'],dv.inputs[0]); k(geo.outputs['Position'],sx.inputs[0]); k(sx.outputs[2],d2.inputs[0]); k(dv.outputs[0],cb.inputs[0]); k(d2.outputs[0],cb.inputs[1]); k(cb.outputs[0],e.inputs[0]); k(e.outputs[0],o.inputs[0])
sc.view_layers[0].material_override=m; cy.samples=1; cy.use_denoising=False; cy.max_bounces=0; cy.sample_clamp_indirect=0; sc.render.filepath=S+f'q-{mode}-{view}.exr'; bpy.ops.render.render(write_still=True)
