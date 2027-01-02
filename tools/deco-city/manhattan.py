"""The flight over Manhattan: two minutes backwards from Lexington Avenue, round the Chrysler Building, to the Flatiron Building, in Blender.

    pip install bpy shapely numpy          once, with the Python that the bpy package asks for (5.3: Python 3.13)
    python3 manhattan.py                   everything: 2880 pictures, then manhattan.mp4 (this needs ffmpeg)
    python3 manhattan.py --frame 120       one picture
    python3 manhattan.py --blend           no pictures, but manhattan.blend with the camera's way, to open in Blender
    python3 manhattan.py --help            size, samples, direction, graphics card

Stop it whenever you like: pictures that are there already are not made again. After a change to the look, empty the folder first.
"""
import argparse,gzip,os,sys,re,shutil,subprocess,time; T0=time.time()
HERE=os.path.dirname(os.path.abspath(__file__))
# ---- the look
FACADE=.004        # brightness of the painted walls; .1 in the flight over Stuttgart
EDGES=.009         # of ornament and edges; .154 there
TALLER=.6          # so much is added to everything above 25 m: 300 m become 465. 0: as in the map
FOG=(250.,1900.)   # m: where the black fog begins and where nothing is left
FOOT=(.02,.52)     # the sky is black up to here and whole from there on (sine of the angle above the horizon)
SKY=[(.36,(.002,0,.001)),(.46,(.045,.0005,.001)),(.56,(.30,.0025,.002)),(.68,(.80,.012,.004))]      # noise -> colour
SECS,FPS=120,24; PIECE=15     # s; every piece of the way builds only the houses that it sees
ap=argparse.ArgumentParser(description='The flight over Manhattan'); ar=ap.add_argument
ar('--out',default=os.path.join(HERE,'manhattan'),help='folder for everything that comes out (default: manhattan, next to this script)')
ar('--size',default='1280x720'); ar('--samples',type=int,default=12,help='per pixel; 16 and more for 1080p')
ar('--forward',action='store_true',help='from the Flatiron Building to Lexington Avenue; uses the same pictures')
ar('--frame',type=int,help='only this one, counted from the Flatiron Building, 0 to %d'%(SECS*FPS-1))
ar('--jobs',type=int,default=2,help='processes side by side, 3 GB of memory for each')
ar('--piece',type=int,help='only these %d s of the way, 0 to %d; that is how the work is shared'%(PIECE,SECS//PIECE-1))
ar('--gpu',choices=['METAL','OPTIX','CUDA','HIP','ONEAPI'],help='render on the graphics card: METAL on a Mac')
ar('--blend',action='store_true',help='save a Blender file in place of pictures'); ar('--film',action='store_true',help='only join the pictures that are there')
AR=ap.parse_args(); OUT=os.path.abspath(AR.out); PICS=os.path.join(OUT,'frames-'+AR.size); os.makedirs(PICS,exist_ok=True); F=SECS*FPS
pic=lambda i: os.path.join(PICS,'%04d.png'%i)
def film():
    miss=[i for i in range(F) if not os.path.exists(pic(i))]
    if miss: print(len(miss),'pictures are missing, no film yet'); return
    if not shutil.which('ffmpeg'): print('no ffmpeg here: install it, then --film'); return
    ls=os.path.join(PICS,'list.txt'); open(ls,'w').write(''.join("file '%04d.png'\nduration %.9f\n"%(i,1/FPS) for i in (range(F) if AR.forward else range(F-1,-1,-1))))
    to=os.path.join(OUT,'manhattan%s-%s.mp4'%('-forward' if AR.forward else '',AR.size))
    subprocess.run(['ffmpeg','-y','-loglevel','error','-f','concat','-i',ls,'-vf','settb=1/%d,setpts=N,vignette=PI/5,noise=alls=5:allf=t,fade=in:0:16,fade=out:%d:18,format=yuv420p'%(FPS,F-18),'-r',str(FPS),'-c:v','libx264','-crf','20','-preset','slow','-movflags','+faststart',to],check=True); print(to)
if AR.film: film(); sys.exit()
if AR.frame is None and AR.piece is None and not AR.blend:      # share the work out, last piece first
    todo=[k for k in range(SECS//PIECE) if any(not os.path.exists(pic(i)) for i in range(k*PIECE*FPS,(k+1)*PIECE*FPS))]; run=[]; bad=0
    while todo or run:
        while todo and len(run)<AR.jobs:
            k=todo.pop(); print('piece',k); sys.stdout.flush(); log=open(os.path.join(OUT,'piece-%d.log'%k),'w')
            run.append((k,subprocess.Popen([sys.executable,os.path.abspath(__file__),*sys.argv[1:],'--piece',str(k)],stdout=log,stderr=subprocess.STDOUT)))
        time.sleep(1)
        for r in run[:]:
            if r[1].poll() is not None:
                run.remove(r); print('piece',r[0],'done' if not r[1].returncode else 'broke off: see piece-%d.log'%r[0],round((time.time()-T0)/60,1),'min'); sys.stdout.flush(); bad+=r[1].returncode!=0
    film(); sys.exit(bad>0)
W_,H_=AR.size.split('x'); sys.argv=['x','deco','fly',W_,H_,str(AR.samples)]; os.environ.update(PB=str(FACADE),DECO=OUT); PAINT=EDGES
# shapes, ornament and paint are those of the other flight
src=open(os.path.join(HERE,'street.py'),encoding='utf8').read().replace("json.load(open(S+'st.json'))","json.load(gzip.open(os.path.join(HERE,'manhattan.json.gz')))")
src=src.replace('(PB*.94+.06)','PAINT').replace('(.06+.94*PB)','PAINT')
for a in('(.006,.005,.013)','(.002,.002,.005)','(.004,.003,.007)','(.010,.010,.028)','(.015,.012,.04)','(.02,.018,.05)'): src=src.replace(a,'('+','.join('%.5f'%(float(x)*.3) for x in a[1:-1].split(','))+')')
src=src.replace('min(200,45+155*','min(330,80+250*')
up=lambda z: z+TALLER*max(0,z-25)       # taller than they are: what stands 300 m high gets 465
cut=lambda a,b: src[src.index(a) if a else 0:src.index(b)]
exec(cut(None,"axis=Vector(to)-Vector(eye); axis.z=0; axis.normalize(); KEY="))      # shapes and ornament
# ---- the way: Broadway from 20th Street, 6th Avenue, a bend over the park, 42nd Street, round the Chrysler Building, Lexington Avenue
X=np.array; way=lambda n:X([q for r in D['r'] if r['n'] in n for q in r['p']])
def fit(n,c,r):                # a straight line through a street
    p=way(n); p=p[np.hypot(*(p-X(c)).T)<r]; m=p.mean(0); return m,np.linalg.svd(p-m)[2][0]
def cross(a,b): k=np.linalg.solve(np.stack([a[1],-b[1]],1),b[0]-a[0]); return a[0]+a[1]*k[0]
ST=[fit(['Broadway'],(-540,-950),330),fit(['6th Avenue'],(-350,-120),520),fit(['West 42nd Street','East 42nd Street'],(300,20),420),fit(['Lexington Avenue'],(780,250),520)]
ST=[(c,u*np.sign(u[1] if i!=2 else u[0])) for i,(c,u) in enumerate(ST)]; u1,u2=ST[1][1],ST[2][1]
CO=[cross(a,b) for a,b in zip(ST,ST[1:])]; A0=CO[0]-ST[0][1]*1190; B1=CO[2]+ST[3][1]*930; FA=B1+ST[3][1]*260
pts=[A0]; at_=[]
for c,r,(_,u),(_,w) in zip(CO,(600.,172.,105.),ST,ST[1:]):       # corners, rounded off
    ang=math.acos(u@w); tl=r*math.tan(ang/2); sg=np.sign(u[1]*w[0]-u[0]*w[1]); n=X((u[1],-u[0]))*sg; a=c-u*tl; o=a+n*r; at_.append(G.LineString(pts+[a]).length); pts+=[o-n*r*math.cos(x)+u*r*math.sin(x) for x in np.linspace(0,ang,80)]
S1,S2,S3=at_; LINE=G.LineString(pts+[B1]); FAR=G.LineString(pts+[FA]); LEN=LINE.length
def curve(keys,sig=70.):       # over metres of the way; straight between the keys, then rounded off
    t=np.arange(-600,LEN+600,2.); y=np.interp(t,*zip(*keys)); g=np.exp(-.5*(np.arange(-280,282,2)/sig)**2); y=np.convolve(np.pad(y,140,'edge'),g/g.sum(),'valid'); return lambda q: float(np.interp(q,t,y))
v_=curve([(0,.55),(180,1),(S2-120,1),(S2+120,.8),(S2+380,1),(S3-120,.8),(S3+80,.6),(S3+330,1),(LEN-200,1),(LEN,.5)])        # speed
ss=np.linspace(0,LEN,4001); tt=np.concatenate([[0],np.cumsum(np.diff(ss)/[v_(x) for x in (ss[1:]+ss[:-1])/2])]); tt/=tt[-1]
z_=curve([(0,215),(330,175),(700,132),(S1+60,128),(S2,142),(S2+130,158),(S2+450,138),(S3-330,150),(S3-60,212),(S3+160,226),(S3+500,178),(LEN,232)])
roll=curve([(0,16),(300,-10),(620,13),(S1,-12),(S1+330,9),(S2+130,-26),(S2+400,11),(S2+640,-9),(S3+80,23),(S3+380,-13),(S3+680,10),(LEN,-6)])
pitch=curve([(0,17),(420,12),(800,7),(S1+200,6),(S2+120,5),(S2+400,4),(S3-420,14),(S3-130,13),(S3+120,8),(S3+500,11),(LEN,15)])
yaw_=curve([(0,-10),(500,-14),(820,-8),(S1+150,0),(S2-60,-3),(S2+110,-15),(S2+330,0),(S3-60,-4),(S3+60,9),(S3+300,0),(LEN,4)])
sway=curve([(0,0),(400,2),(800,3),(S1+200,-2),(S2,0),(S2+400,-3),(S3-200,2),(S3,0),(LEN-400,-3),(LEN,0)])
def pose(q):
    s=float(np.interp(q,tt,ss)); at=lambda s:X(FAR.interpolate(s).coords[0]); p=at(s); a=at(s+62)-at(max(0,s-8)); n=at(s+4)-at(s); n/=np.hypot(*n)
    p=p+X((n[1],-n[0]))*sway(s); y=math.atan2(a[1],a[0])+math.radians(yaw_(s)); e=math.radians(pitch(s)); return Vector((*p,z_(s))),Vector((math.cos(y)*math.cos(e),math.sin(y)*math.cos(e),math.sin(e))),math.radians(roll(s))
P0,P1=(0,1) if AR.blend else (max(0,AR.frame-2)/(F-1),min(F-1,AR.frame+2)/(F-1)) if AR.frame is not None else (AR.piece*PIECE*FPS/(F-1),min(1,(AR.piece+1)*PIECE*FPS/(F-1)))
SEE=[pose(P0+(P1-P0)*i/90) for i in range(91)]; EY=X([p[0][:] for p in SEE]); DR=X([p[1][:2] for p in SEE]); DR/=np.hypot(*DR.T)[:,None]
def seen(x,y,r=40):            # ever in the picture?
    v=X((x,y))-EY[:,:2]; d=np.hypot(*v.T); return bool(((d<r+60)|((v*DR).sum(1)>d*.55-r)).any())
def faces_us(w):
    a,t,n,L=w; return bool((((EY[:,:2]-X(a))@X(n)>0)&(((X(a)+X(t)*L/2-EY[:,:2])*DR).sum(1)>-20-L/2)).any())
windows_of=lambda c:[w for w in fronts(c) if faces_us(w)]
_crown=crown
def crown(kind,q,z,t): _crown(kind,scale(q,min(1,13/math.sqrt(q.area))) if kind=='organ' else q,z,t)      # pipes as wide as a bus are no ornament
K=-u1*.8+u2*.6; KEY=tuple(K/np.hypot(*K))+(0.,); axis=Vector(KEY); road=unary_union([G.LineString(r['p']) for r in D['r'] if not r['t']])
E=LINE.interpolate(LINE.length/2); NEARBY=LINE.buffer(420)
BOX={}
def flush(least=0):            # lists of points are heavy: into plain arrays with them
    for k,(v,f,u) in M.items():
        if len(f)<=least: continue
        b=BOX.setdefault(k,[[],[],[],[],[]]); b[0].append(np.array(v,np.float32).ravel()); n=np.array([len(q) for q in f],np.int32); b[1].append(n); b[2].append(np.array(u,np.float32).ravel())
        if k=='wall': e=np.array([EX[i] for i in range(len(f))],np.float32).repeat(n,axis=0); b[3].append(e[:,:2].ravel()); b[4].append(e[:,2:].ravel()); EX.clear()
        v.clear(); f.clear(); u.clear()
def mesh(k):
    v,n,u,h,l=[np.concatenate(x) if x else None for x in BOX.pop(k)]; me=bpy.data.meshes.new(k); c=len(v)//3; me.vertices.add(c); me.vertices.foreach_set('co',v); me.loops.add(c); me.loops.foreach_set('vertex_index',np.arange(c,dtype=np.int32)); me.polygons.add(len(n)); me.polygons.foreach_set('loop_start',np.concatenate([[0],np.cumsum(n)[:-1]]).astype(np.int32))
    for a,x in(('UVMap',u),('HS',h),('LT',l)):
        if x is not None: me.uv_layers.new(name=a).data.foreach_set('uv',x)
    me.update(calc_edges=True); me.materials.append(ms[k]); o=bpy.data.objects.new(k,me); sc.collection.objects.link(o)
# ---- houses. Who has parts in the map is built of them, the others step back by themselves, up to their real height
num=lambda s:float(re.match(r'[\d.]+',str(s).replace(',','.'))[0]) if s and re.match(r'[\d.]+',str(s)) else None
def poly(b):
    p=G.Polygon(b['p']).buffer(0)
    if p.geom_type=='MultiPolygon': p=max(p.geoms,key=lambda g:g.area)
    return G.Polygon(p.exterior).simplify(.4) if not p.is_empty else p
def tall(t): return num(t.get('height')) or (num(t.get('building:levels')) or 0)*3.6 or None
parts=[(poly(b),b['t']) for b in D['pt']]; parts=[(p,t) for p,t in parts if p.area>12]; tree=__import__('shapely').STRtree([p for p,_ in parts])
def cone(p,z,h,m='roof2'):
    c=ringof(p.convex_hull); o=p.centroid; 
    for i,a in enumerate(c): b=c[(i+1)%len(c)]; L=math.dist(a,b); face('wall',[(*a,z),(*b,z),(o.x,o.y,z+h)],[(0,z),(L,z),(L/2,z+h)]); EX[len(M['wall'][1])-1]=(CUR[0],CUR[1],L,z+h+99)
def tower(b,p,ps,R,d):
    sty,crw=STYLES[R.randrange(6)]; top=max(z1 for _,_,z1,_ in ps); CUR[:]=[top*1.05,R.random()+(2 if NEAR[0] else 0)]; spire=any('pyram' in t.get('roof:shape','') for *_,t in ps)
    for q,z0,z1,t in sorted(ps,key=lambda x:x[2]):
        rh=min((num(t.get('roof:height')) or 0)*1.5,z1-z0)
        if 'pyram' in t.get('roof:shape',''):
            if z1-rh>z0+1: block(q,z0,z1-rh); dress(ringof(q),max(8,z0),z1-rh,sty)
            cone(q,z1-rh,rh); continue
        block(q,z0,z1)
        if z1-z0>5: dress(ringof(q),max(8 if d<60 else 0,z0),z1,sty)
        elif NEAR[0] and z0>150:
            for v in windows_of(ringof(q)):
                if v[3]>3: kk=max(1,round(v[3]/2.2)); [pl('glow',v,pointed((i+.5)*v[3]/kk,v[3]/kk*.5,z0+.4,z1-.3),.1) for i in range(kk)]
    q,z0,z1,t=max(ps,key=lambda x:x[2])
    if not spire and b['t'].get('name')!='Chrysler Building' and 60<q.area<2600 and z1>50: crown(crw,q if q.area<900 else scale(q,30/math.sqrt(q.area)),z1,obb(q)[1])
def chrysler(p,t):             # seven arches, one behind the other, on all four sides, with slits of light like rays
    ce=p.centroid; n=(-t[1],t[0]); z=up(200)
    for k in range(7):
        w=32*(1-k*.118); z0=z+k*13; h=w*.62; q=lambda a,b:(ce.x+t[0]*a+n[0]*b,ce.y+t[1]*a+n[1]*b); sq=[q(-w/2,-w/2),q(w/2,-w/2),q(w/2,w/2),q(-w/2,w/2)]; c=ringof(G.Polygon(sq)); CUR[1]=2.5
        block(G.Polygon(c).buffer(-.4,join_style=2),z0-10,z0+h*.7)
        for v in fronts(c):
            L=v[3]; P=lambda r,x,o=0:(L/2+r*math.cos(x),z0+r*1.6*math.sin(x))
            pl('trim',v,[P(L/2,math.pi*i/20) for i in range(21)],.0); pl('deep',v,[P(L/2-.9,math.pi*i/20) for i in range(21)],.1)
            for i in range(9 if k<5 else 5):
                m=9 if k<5 else 5; a0,a1=math.pi*(i+.18)/m,math.pi*(i+.82)/m; pl('glow',v,[P(L*.27,a0+.03),P(L*.27,a1-.03),P(L*.455,(a0+a1)/2)],.2)
    zt=z+6*13+10; box('dark',(ce.x,ce.y),t,6,6,zt-4,zt+10,.5); box('trimL',(ce.x,ce.y),t,2.4,2.4,zt+10,up(319),.06)
def own(b,p,h,R,d):
    sty,crw=STYLES[R.randrange(6)]; CUR[:]=[h*1.05,R.random()+(2 if NEAR[0] else 0)]; zb=h if h<42 else min(40,h*R.uniform(.2,.4)); lo=8 if d<60 else 0
    block(p,0,zb); dress(ringof(p),lo,zb,sty); q=p; z=zb
    if h<42:
        q=inset(p,2.2)
        if R.random()<.5 and q.area>40: block(q,h,h+3.5)
        return
    n=2 if h<90 else 3
    for j in range(n):
        x=inset(q,1.2+math.sqrt(q.area)*R.uniform(.05,.10)); q=x if not x.is_empty and x.area>90 else q
        z1=zb+(h-zb)*((j+1)/n)**.8; block(q,z,z1); dress(ringof(q),z,z1,sty); z=z1
    if R.random()<.8: crown(crw,q if q.area<700 else scale(q,26/math.sqrt(q.area)),z,obb(q)[1])
hs_=[]; taken=[]; kinds=[0,0]; ALL=[]
for b in D['b']:
    try: p=poly(b)
    except Exception: continue
    if not p.is_empty and p.area>=25: ALL.append((b,p))
STR=__import__('shapely').STRtree; near_=STR([p for _,p in ALL]); kept=set()
for n_,(b,p) in enumerate(ALL):
    if any(j in kept and ALL[j][1].intersection(p).area>.3*min(p.area,ALL[j][1].area) for j in near_.query(p)): continue      # mapped twice
    kept.add(n_); c=p.centroid; d=LINE.distance(p); R=random.Random(b['id']*7+3)
    if not seen(c.x,c.y,math.sqrt(p.area)): continue
    ps=[]
    for i in tree.query(p):
        q,t=parts[i]
        if q.intersection(p).area>.6*q.area: ps.append((q,up(num(t.get('min_height')) or (num(t.get('building:min_level')) or 0)*3.6),up(tall(t) or 0),t))
    ps=[x for x in ps if x[2]>x[1]+.5]; h=up(tall(b['t']) or 0) or max([x[2] for x in ps],default=17)
    if d>1100 and h<70: continue
    taken.append(p); hs_.append(h); NEAR[0]=d<(230 if h<120 else 420)
    chr_='Chrysler Building'==b['t'].get('name')
    if chr_: ps=[(x[0],x[1],min(x[2],up(200)),{}) for x in ps if x[1]<up(195)]; chrysler(p,obb(p)[1])
    if ps and unary_union([x[0] for x in ps]).area>.55*p.area: tower(b,p,ps,R,d); kinds[0]+=1
    else: own(b,p,h,R,d); kinds[1]+=1
    NEAR[0]=False; flush(30000)
flush(); print('houses',kinds,'faces',sum(len(n) for b in BOX.values() for n in b[1]),'s',round(time.time()-T0)); sys.stdout.flush()
tr=__import__('shapely').STRtree(taken); bad={}
for i in range(int(P0*(F-1)),int(P1*(F-1))+1,3):         # does anything stand in the way?
    e=pose(i/(F-1))[0]; g=G.Point(e.x,e.y)
    for j in tr.query(g.buffer(9)):
        if hs_[j]>e.z-5 and taken[j].distance(g)<9: bad.setdefault((round(hs_[j]),),[]).append((i,round(taken[j].distance(g),1)))
if bad: print('in the way',{k:(v[0],v[-1],min(x[1] for x in v)) for k,v in bad.items()})
# ---- ground
face('ground',[(-5000,-5000,0),(5000,-5000,0),(5000,5000,0),(-5000,5000,0)])
big={'primary','secondary','trunk'}; wd=lambda r:10.5 if r['k'] in big else 5.
walk=unary_union([G.LineString(r['p']).buffer(wd(r)) for r in D['r'] if not r['t']]).intersection(NEARBY); pav=NEARBY.difference(walk).simplify(.15)
for q in (pav.geoms if pav.geom_type=='MultiPolygon' else [pav]):
    if q.area<20: continue
    lid('pave',q,.16)
    for ring in [q.exterior]+list(q.interiors):
        c=list(ring.coords)
        for a,b in zip(c,c[1:]): face('kerb',[(a[0],a[1],0),(b[0],b[1],0),(b[0],b[1],.16),(a[0],a[1],.16)])
flush(); exec(cut("def nodes(m):","for k,(v,f,u) in M.items():"))       # the paint
for k in list(BOX): mesh(k)
for k in('D','parts','tree','ALL','near_','tr'): globals().pop(k,None)
__import__('gc').collect()
# ---- the red sky: nearly black to burning, in streaks
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; nt=w.node_tree; bg=nt.nodes['Background']; A=nt.nodes.new; lk=nt.links.new
tc=A('ShaderNodeTexCoord'); mp=A('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1.3,1.3,5); no=A('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=2.4; no.inputs['Detail'].default_value=7; no.inputs['Roughness'].default_value=.56; cr=A('ShaderNodeValToRGB'); e=cr.color_ramp.elements
for i,(p,c) in enumerate(SKY):
    q=e[i] if i<2 else e.new(p); q.position=p; q.color=(*c,1)
lk(tc.outputs['Generated'],mp.inputs[0]); lk(mp.outputs[0],no.inputs['Vector']); lk(no.outputs[0],cr.inputs[0]); lp=A('ShaderNodeLightPath'); mx=A('ShaderNodeMix'); mx.data_type='RGBA'; lk(lp.outputs['Is Camera Ray'],mx.inputs[0]); mx.inputs[6].default_value=(.012,.006,.012,1); sx=A('ShaderNodeSeparateXYZ'); fg=A('ShaderNodeMapRange'); fg.interpolation_type='SMOOTHERSTEP'; fm=A('ShaderNodeVectorMath'); fm.operation='SCALE'; lk(tc.outputs['Generated'],sx.inputs[0]); lk(sx.outputs[2],fg.inputs[0])
for i,v in((1,FOOT[0]),(2,FOOT[1]),(3,0.),(4,1.)): fg.inputs[i].default_value=v
lk(cr.outputs[0],fm.inputs[0]); lk(fg.outputs[0],fm.inputs['Scale']); lk(fm.outputs[0],mx.inputs[7]); lk(mx.outputs[2],bg.inputs[0]); bg.inputs[1].default_value=1
for k,c in(('ground',(0,0,0)),('pave',(0,0,0)),('kerb',(0,0,0)),('stone2',(.0025,.002,.004)),('pipe',(.62,.17,.045))): (bpy.data.objects[k].data.materials.__setitem__(0,flat(k+'f',c)) if k in bpy.data.objects else None)
# black fog: it swallows the far end of the town and the foot of the sky
for m in bpy.data.materials:
    for e in [x for x in m.node_tree.nodes if x.type=='EMISSION'] if m.node_tree else ():
        es=e.inputs[1].default_value*(.35 if re.match(r'(roof2?|dark|pane|copper)$',m.name) else 1); A=m.node_tree.nodes.new; cd=A('ShaderNodeCameraData'); r=A('ShaderNodeMapRange'); r.interpolation_type='SMOOTHERSTEP'
        for i,v in((1,FOG[0]),(2,FOG[1]),(3,es),(4,0.)): r.inputs[i].default_value=v
        m.node_tree.links.new(cd.outputs['View Distance'],r.inputs[0]); m.node_tree.links.new(r.outputs[0],e.inputs[1])
cam=bpy.data.cameras.new('c'); cam.angle=math.radians(72); cam.clip_end=6000; cam.clip_start=.5; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
sc.render.engine='CYCLES'; cy=sc.cycles; cy.samples=N; cy.use_adaptive_sampling=False; cy.use_denoising=False; cy.max_bounces=0; cy.pixel_filter_type='BLACKMAN_HARRIS'
sc.render.resolution_x=W; sc.render.resolution_y=H; sc.view_settings.view_transform='Standard'; sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_depth='8'; sc.render.use_persistent_data=True
if AR.piece is not None and not AR.gpu and AR.jobs>1: sc.render.threads_mode='FIXED'; sc.render.threads=max(1,(os.cpu_count() or 4)//AR.jobs)
if AR.gpu:
    pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type=AR.gpu; pr.get_devices(); sc.cycles.device='GPU'
    for x in pr.devices: x.use=x.type==AR.gpu
    print('on',[x.name for x in pr.devices if x.use])
from mathutils import Matrix
co.rotation_mode='QUATERNION'; last=None
def place(i):
    global last
    ps,dr,ro=pose(i/(F-1)); q=(dr.to_track_quat('-Z','Y').to_matrix()@Matrix.Rotation(ro,3,'Z')).to_quaternion()
    if last and last.dot(q)<0: q.negate()
    last=q.copy(); co.location=ps; co.rotation_quaternion=q
print('ready',round(time.time()-T0),'s'); sys.stdout.flush()
if AR.blend:
    sc.render.fps=FPS; sc.frame_start=1; sc.frame_end=F
    for k in range(F): place(k if AR.forward else F-1-k); co.keyframe_insert('location',frame=k+1); co.keyframe_insert('rotation_quaternion',frame=k+1)
    sc.frame_set(1); sc.render.filepath='//frames/'; to=os.path.join(OUT,'manhattan.blend'); bpy.ops.wm.save_as_mainfile(filepath=to,compress=True); print(to); sys.exit()
for i in [AR.frame] if AR.frame is not None else range(min(F,(AR.piece+1)*PIECE*FPS)-1,AR.piece*PIECE*FPS-1,-1):
    if AR.frame is None and os.path.exists(pic(i)): continue
    t=time.time(); place(i); sc.render.filepath=pic(i); bpy.ops.render.render(write_still=True); print('picture',i,round(time.time()-t,1),'s'); sys.stdout.flush()
