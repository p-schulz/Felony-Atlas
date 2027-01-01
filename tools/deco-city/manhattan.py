"""The flight over Manhattan: 30 s from the Chrysler Building backwards to the Empire State Building, in Blender.

    pip install bpy shapely numpy          once, with the Python that the bpy package asks for (5.3: Python 3.13)
    python3 manhattan.py                   everything: 720 pictures, then manhattan.mp4 (this needs ffmpeg)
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
SECS,FPS=30,24
ap=argparse.ArgumentParser(description='The flight over Manhattan'); ar=ap.add_argument
ar('--out',default=os.path.join(HERE,'manhattan'),help='folder for everything that comes out (default: manhattan, next to this script)')
ar('--size',default='1280x720'); ar('--samples',type=int,default=12,help='per pixel; 16 and more for 1080p')
ar('--forward',action='store_true',help='from the Empire State Building to the Chrysler Building; uses the same pictures')
ar('--frame',type=int,help='only this one, counted from the Empire State Building, 0 to %d'%(SECS*FPS-1))
ar('--part',default='1/1',help='2/3: the second of three processes that share the work. 5 GB of memory each, twice that while it builds')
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
W_,H_=AR.size.split('x'); sys.argv=['x','deco','fly',W_,H_,str(AR.samples)]; os.environ.update(PB=str(FACADE),DECO=OUT); PAINT=EDGES
# shapes, ornament and paint are those of the other flight
src=open(os.path.join(HERE,'street.py'),encoding='utf8').read().replace("json.load(open(S+'st.json'))","json.load(gzip.open(os.path.join(HERE,'manhattan.json.gz')))")
src=src.replace('(PB*.94+.06)','PAINT').replace('(.06+.94*PB)','PAINT')
for a in('(.006,.005,.013)','(.002,.002,.005)','(.004,.003,.007)','(.010,.010,.028)','(.015,.012,.04)','(.02,.018,.05)'): src=src.replace(a,'('+','.join('%.5f'%(float(x)*.3) for x in a[1:-1].split(','))+')')
src=src.replace('min(200,45+155*','min(330,80+250*')
up=lambda z: z+TALLER*max(0,z-25)       # taller than they are: what stands 300 m high gets 465
cut=lambda a,b: src[src.index(a) if a else 0:src.index(b)]
exec(cut(None,"axis=Vector(to)-Vector(eye); axis.z=0; axis.normalize(); KEY="))      # shapes and ornament
# ---- the way: 6th Avenue, a bend over the park, 42nd Street
X=np.array; way=lambda n:X([q for r in D['r'] if r['n'] in n for q in r['p']])
def fit(p): c=p.mean(0); u=np.linalg.svd(p-c)[2][0]; return c,u
near=lambda p,c,r: p[np.hypot(*(p-X(c)).T)<r]
c1,u1=fit(near(way(['6th Avenue']),(-350,-120),520)); c2,u2=fit(near(way(['West 42nd Street','East 42nd Street']),(150,100),420))
u1=u1*np.sign(u1[1]); u2=u2*np.sign(u2[0]); k=np.linalg.solve(np.stack([u1,-u2],1),c2-c1); C=c1+u1*k[0]
RAD=172.; ang=math.acos(u1@u2); tl=RAD*math.tan(ang/2); A0=C-u1*1040; A1=C-u1*tl; B0=C+u2*tl; B1=C+u2*600; rn=X((u1[1],-u1[0])); O=A1+rn*RAD
pts=[A0+(A1-A0)*i/200 for i in range(200)]+[O-rn*RAD*math.cos(a)+u1*RAD*math.sin(a) for a in np.linspace(0,ang,80)]+[B0+(B1-B0)*i/100 for i in range(1,131)]
LINE=G.LineString(pts[:280]+[B1]); FAR=G.LineString(pts)
def curve(keys,sig=.05):       # straight between the keys, then rounded off
    t=np.linspace(-.3,1.3,1601); y=np.interp(t,*zip(*keys)); g=np.exp(-.5*(np.arange(-250,251)*.001/sig)**2); y=np.convolve(np.pad(y,250,'edge'),g/g.sum(),'valid'); return lambda q: float(np.interp(q,t,y))
s_=curve([(0,0),(.47,.50),(.66,.67),(1,1)],.07); s0,s1=s_(0),s_(1)
z_=curve([(0,185),(.24,118),(.42,122),(.56,150),(.72,138),(1,222)]); roll=curve([(0,20),(.2,-16),(.36,8),(.54,-27),(.76,14),(1,-5)]); pitch=curve([(0,22),(.14,9),(.3,6),(.5,5),(.66,4),(1,20)]); yaw_=curve([(0,-30),(.10,-22),(.26,0),(.42,-4),(.53,-15),(.66,0),(1,0)]); sway=curve([(0,0),(.2,-4),(.4,0),(.72,0),(.85,-4),(1,3)])
def pose(q):
    s=(s_(q)-s0)/(s1-s0)*LINE.length; at=lambda s:X(FAR.interpolate(s).coords[0]); p=at(s); a=at(s+55+10*q)-at(max(0,s-8)); n=at(s+4)-at(s); n/=np.hypot(*n)
    p=p+X((n[1],-n[0]))*sway(q); y=math.atan2(a[1],a[0])+math.radians(yaw_(q)); e=math.radians(pitch(q)); return Vector((*p,z_(q))),Vector((math.cos(y)*math.cos(e),math.sin(y)*math.cos(e),math.sin(e))),math.radians(roll(q))
SEE=[(pose(i/60)) for i in range(61)]; EY=X([p[0][:] for p in SEE]); DR=X([p[1][:2] for p in SEE]); DR/=np.hypot(*DR.T)[:,None]
def seen(x,y,r=40):            # ever in the picture?
    v=X((x,y))-EY[:,:2]; d=np.hypot(*v.T); return bool(((d<r+60)|((v*DR).sum(1)>d*.55-r)).any())
def faces_us(w):
    a,t,n,L=w; return bool((((EY[:,:2]-X(a))@X(n)>0)&(((X(a)+X(t)*L/2-EY[:,:2])*DR).sum(1)>-20-L/2)).any())
windows_of=lambda c:[w for w in fronts(c) if faces_us(w)]
_crown=crown
def crown(kind,q,z,t): _crown(kind,scale(q,min(1,13/math.sqrt(q.area))) if kind=='organ' else q,z,t)      # pipes as wide as a bus are no ornament
K=-u1*.8+u2*.6; KEY=tuple(K/np.hypot(*K))+(0.,); axis=Vector(KEY); road=unary_union([G.LineString(r['p']) for r in D['r'] if not r['t']])
E=LINE.interpolate(LINE.length/2); NEARBY=LINE.buffer(420)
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
hs_=[]; taken=[]; kinds=[0,0,0]
for b in D['b']:
    try: p=poly(b)
    except Exception: continue
    if p.is_empty or p.area<25: continue
    c=p.centroid; d=LINE.distance(p); R=random.Random(b['id']*7+3)
    if not seen(c.x,c.y,math.sqrt(p.area)): continue
    ps=[]
    for i in tree.query(p):
        q,t=parts[i]
        if q.intersection(p).area>.6*q.area: ps.append((q,up(num(t.get('min_height')) or (num(t.get('building:min_level')) or 0)*3.6),up(tall(t) or 0),t))
    ps=[x for x in ps if x[2]>x[1]+.5]; h=up(tall(b['t']) or 0) or max([x[2] for x in ps],default=17)
    if d>1100 and h<70: continue
    if any(t.intersection(p).area>.3*min(p.area,t.area) for t in taken if t.distance(p)<.1): continue
    taken.append(p); hs_.append(h); NEAR[0]=d<(230 if h<120 else 420)
    chr_='Chrysler Building'==b['t'].get('name')
    if chr_: ps=[(x[0],x[1],min(x[2],up(200)),{}) for x in ps if x[1]<up(195)]; chrysler(p,obb(p)[1])
    if ps and unary_union([x[0] for x in ps]).area>.55*p.area: tower(b,p,ps,R,d); kinds[0]+=1
    else: own(b,p,h,R,d); kinds[1]+=1
    NEAR[0]=False
R=random.Random(11)            # and what lies beyond the map
for i in range(900):
    a=R.uniform(0,math.tau); d=R.uniform(0,1900); x,y=E.x+(1500+d)*math.cos(a),E.y+(1500+d)*math.sin(a)
    if not seen(x,y): continue
    import shapely.affinity as AF; w=R.uniform(20,46); q=AF.rotate(G.box(x-w/2,y-w*.35,x+w/2,y+w*.35),math.degrees(math.atan2(u1[1],u1[0]))+R.choice((0,90))); deco(None,q,20,road,random.Random(i*13+1),False); kinds[2]+=1
print('houses',kinds,'faces',sum(len(m[1]) for m in M.values()),'s',round(time.time()-T0)); sys.stdout.flush()
tr=__import__('shapely').STRtree(taken); bad={}
for i in range(0,F,3):         # does anything stand in the way?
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
ms_src=cut("def nodes(m):","if view not in('high','sky') and mode=='deco':"); exec(ms_src)
import gc; M.clear(); EX.clear(); [globals().pop(k,None) for k in('D','parts','tree','A1','A2','v','f','u','e','hs','lt','tr','solid')]; gc.collect()
try: import ctypes; ctypes.CDLL('libc.so.6').malloc_trim(0)
except Exception: pass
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
a,b=map(int,AR.part.split('/'))
for i in [AR.frame] if AR.frame is not None else range(F-a,-1,-b):
    if AR.frame is None and os.path.exists(pic(i)): continue
    t=time.time(); place(i); sc.render.filepath=pic(i); bpy.ops.render.render(write_still=True); print('picture',i,round(time.time()-t,1),'s'); sys.stdout.flush()
if AR.frame is None: film()
