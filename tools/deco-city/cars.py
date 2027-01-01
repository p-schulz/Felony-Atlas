import sys,math,bpy,time
from mathutils import Vector
import os; S=os.environ['DECO']+'/'
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def mat(n,rgb,r,m=0,e=None,es=1,coat=0):
    x=bpy.data.materials.new(n); x.use_nodes=True; b=x.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*rgb,1); b.inputs['Roughness'].default_value=r; b.inputs['Metallic'].default_value=m; b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.06
    if e: b.inputs['Emission Color'].default_value=(*e,1); b.inputs['Emission Strength'].default_value=es
    return x
P={n:mat('p_'+n,c,.35,.0,coat=1) for n,c in dict(black=(.012,.012,.016),oxblood=(.13,.010,.012),bottle=(.012,.05,.04),bone=(.55,.48,.36),navy=(.015,.022,.05),amber=(.5,.22,.02),grey=(.10,.10,.11)).items()}
GL=mat('c_glass',(.01,.012,.016),.05); CH=mat('c_chrome',(.75,.72,.68),.16,1); TY=mat('c_tyre',(.012,.012,.012),.85); WW=mat('c_white',(.6,.56,.48),.7); HL=mat('c_head',(1,.9,.7),.3,0,(1,.72,.4),14); TL=mat('c_tail',(1,.05,.03),.3,0,(1,.03,.02),6); RED=mat('c_red',(.8,.03,.02),.25,0,(1,.04,.02),1.5); SG=mat('c_sign',(1,.8,.5),.5,0,(1,.62,.28),3)
def sup(c,r,p=2.5,q=2.5,cut=None,taper=0,n=(40,24)):       # a superellipsoid; taper: narrower to the front
    v=[];f=[]; sg=lambda x,e:math.copysign(abs(x)**e,x)
    for i in range(n[1]+1):
        a=-math.pi/2+math.pi*i/n[1]
        for j in range(n[0]):
            b=2*math.pi*j/n[0]; x=sg(math.cos(a),2/q)*sg(math.cos(b),2/p); y=sg(math.cos(a),2/q)*sg(math.sin(b),2/p); z=sg(math.sin(a),2/q); k=1-taper*(x+1)/2
            v.append((c[0]+x*r[0],c[1]+y*r[1]*k,max(c[2]+z*r[2],cut if cut is not None else -9)))
    for i in range(n[1]):
        for j in range(n[0]): k=(j+1)%n[0]; f.append((i*n[0]+j,i*n[0]+k,(i+1)*n[0]+k,(i+1)*n[0]+j))
    return v,f
def ob(n,vf,m,smooth=True,link=True):
    me=bpy.data.meshes.new(n); me.from_pydata(*[vf[0],[],vf[1]]); me.validate(); me.materials.append(m)
    if smooth: me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); return o
def bx(c,r): 
    v=[(c[0]+a*r[0],c[1]+b*r[1],c[2]+d*r[2]) for a in(-1,1) for b in(-1,1) for d in(-1,1)]; return v,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
def extr(pts,y0,y1):          # side outline through the car
    n=len(pts); v=[(x,y0,z) for x,z in pts]+[(x,y1,z) for x,z in pts]; return v,[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)]
def extx(pts,x0,x1): n=len(pts); v=[(x0,y,z) for y,z in pts]+[(x1,y,z) for y,z in pts]; return v,[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)]
def lathe(c,prof,n=36):       # round y
    v=[(c[0]+r*math.cos(2*math.pi*j/n),c[1]+y,c[2]+r*math.sin(2*math.pi*j/n)) for r,y in prof for j in range(n)]; return v,[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j) for i in range(len(prof)-1) for j in range(n)]
def apply(o):
    bpy.context.view_layer.update(); d=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(d)); o.modifiers.clear(); o.data=me
def join(vfs):
    v=[];f=[]
    for a,b in vfs: k=len(v); v+=a; f+=[tuple(i+k for i in q) for q in b]
    return v,f
def rounded(pts,r=.05,k=4):
    out=[]; n=len(pts)
    for i in range(n):
        a,b,c=(Vector(pts[(i+d)%n]) for d in(-1,0,1)); u=(a-b); w=(c-b); q=min(r,u.length*.45,w.length*.45); p0=b+u.normalized()*q; p1=b+w.normalized()*q
        for j in range(k+1): t=j/k; x=p0*(1-t)**2+b*2*t*(1-t)+p1*t*t; out.append((x.x,x.y))
    return out
def car(name,paint,paint2=None,L=5.1,wb=(1.55,-1.55),hood=(1.25,.52,.60),cab=(-.55,1.28,.72,.70),tail=(-1.6,1.0),fend=1,wins=3,extra=None,box=None,wing=(.95,.95)):
    hh=hood[1]; zc=.66
    parts=[sup((0,0,zc),(L/2-.12,.76,.33),3.2,3,taper=.10)]
    parts.append(sup((hood[0],0,.78),(L/2-hood[0]-.02,hh,.36),2.6,2.4,taper=.34))             # bonnet
    if not box: parts.append(sup((tail[0],0,.72),(tail[1],.66,.42),2.2,2.2))
    cx,clen,chw,cz=cab; cabin=sup((cx,0,.86),(clen,chw,cz),2.7,2.5); parts.append(cabin)
    for s in(-1,1):
        parts.append(sup((wb[0]+.02,s*.72,.50),(wing[0]*.86,.24,.42),2.1,2.1)); parts.append(sup((wb[0]-.5,s*.70,.40),(.95,.2,.2),2,2))
        parts.append(sup((wb[1]-.12,s*.72,.50),(wing[1],.24,.42),2.1,2.1))
        parts.append(sup((0,s*.80,.30),(1.25,.13,.05),4,2))           # running board
    if box: parts.append(sup(*box))
    o=ob(name+'_b',join(parts),P[paint]); m=o.modifiers.new('r','REMESH'); m.mode='VOXEL'; m.voxel_size=.026; m.use_smooth_shade=True; s=o.modifiers.new('s','SMOOTH'); s.factor=.5; s.iterations=7
    apply(o)
    cut=[lathe((w,s*.9,.36),[(0,-.34),(.43,-.34),(.43,.34),(0,.34)]) for w in wb for s in(-1,1)]
    c=ob('cut',join(cut),P[paint],False); cut2=[]
    top=.86+cz; x0,x1=cx-clen,cx+clen
    if wins:
        za,zb=1.10,top-.16; f=lambda z:1-((z-.86)/cz)**2.5; r=lambda z:clen*max(0,f(z))**(1/2.5); A,B=cx+r(za)-.24,cx+r(zb)-.16; C,Dd=cx-r(za)+(.34 if wins>1 else .7),cx-r(zb)+.20
        n=wins
        for i in range(n):
            a0,a1=i/n,(i+1)/n; g=.035; lo=lambda t:A+(C-A)*t; hi=lambda t:B+(Dd-B)*t
            cut2.append(extr(rounded([(lo(a0)-g,za),(hi(a0)-g,zb),(hi(a1)+g,zb),(lo(a1)+g,za)],.09),-1.2,1.2))
        w=chw-.17; cut2.append(extx(rounded([(-w,1.12),(-w*.82,zb-.0),(-.03,zb+.02),(-.03,1.12)],.07),cx+.2,x1+.3)); cut2.append(extx(rounded([(w,1.12),(w*.82,zb),(.03,zb+.02),(.03,1.12)],.07),cx+.2,x1+.3))
        if not box: cut2.append(extx(rounded([(-.42,1.18),(-.34,zb-.04),(.34,zb-.04),(.42,1.18)],.1),x0-.3,cx-.2))
    for v in [cut]+[[q] for q in cut2]:
        k=ob('k',join(v),P[paint],False); k.data.update(); import bmesh; bm=bmesh.new(); bm.from_mesh(k.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(k.data)
        b=o.modifiers.new('b','BOOLEAN'); b.operation='DIFFERENCE'; b.object=k; b.solver='MANIFOLD' if 'MANIFOLD' in [e.identifier for e in b.bl_rna.properties['solver'].enum_items] else 'EXACT'; apply(o); bpy.data.objects.remove(k)
    bpy.data.objects.remove(c)
    o.data.polygons.foreach_set('use_smooth',[True]*len(o.data.polygons)); o.data.materials.clear(); o.data.materials.append(P[paint]); w=o.modifiers.new('a','WEIGHTED_NORMAL') if False else None
    R=[o]
    if paint2:          # the second colour: cabin and bonnet, by height
        o.data.materials.append(P[paint2]) 
        for p in o.data.polygons:
            q=p.center
            if q.z>.93 and abs(q.y)<.80 or (q.z>.5 and abs(q.y)<.62 and False): p.material_index=1
    R.append(ob(name+'_g',sup((cx,0,.86),(clen-.05,chw-.05,cz-.05),2.7,2.5),GL))
    R.append(ob(name+'_f',bx((0,0,.34),(L/2-.9,.6,.08)),TY,False))
    for w in wb:
        for s in(-1,1):
            c=(w,s*.80,.35); R+= [ob('t',lathe(c,[(.2,-.1),(.33,-.1),(.35,-.07),(.35,.07),(.33,.1),(.2,.1)]),TY),ob('w',lathe((w,s*.902,.35),[(.21,0),(.305,0)]),WW),ob('h',lathe((w,s*.80,.35),[(.215,s*.1),(.2,s*.085),(.1,s*.13),(.0,s*.15)]),CH)]
    nose=L/2
    # grille: a fan of bars, high and narrow, and the lamps on the wings
    g=[]
    for k in range(-5,6): y=k*.052; ht=.66*(1-(abs(k)/7.2)**2); xx=nose-.06-.10*(abs(k)/5)**2; g.append(bx((xx,y,.40+ht/2),(.06,.014,ht/2)))
    R.append(ob('gr',join(g),CH,False)); R.append(ob('gk',sup((nose-.17,0,.66),(.13,.30,.37),2.4,2.2),TY))
    R.append(ob('bon',bx(((nose+cx+clen)/2-.1,0,1.135),((nose-cx-clen)/2+.0,.012,.016)),CH,False)); R.append(ob('orn',sup((nose-.22,0,1.12),(.2,.02,.055),2,2),CH))
    for s in(-1,1):
        x=wb[0]+.55; R+=[ob('hl',sup((x+.06,s*.66,.80),(.2,.125,.125),2,2),CH),ob('hg',sup((x+.19,s*.66,.80),(.085,.105,.105),2,2),HL),ob('tl',sup((wb[1]-wing[1]-.02,s*.70,.66),(.06,.05,.085),2,2),TL)]
        for k in range(3): R.append(ob('st',bx((-.05-.0*k,s*(.79),.60+.045*k),(.75-.14*k,.01,.007)),CH,False))
    for e in((nose+.07,.42),(-nose-.02,.42)): R.append(ob('bu',sup((e[0],0,e[1]),(.055,.84,.07),5,2.4),CH))
    if extra: R+=extra(nose,cx,top)
    col=bpy.data.collections.new('car_'+name); sc.collection.children.link(col)
    for q in R: sc.collection.objects.unlink(q); col.objects.link(q)
    return col
def police(n,cx,top): return [ob('be',lathe((cx,0,0),[(0,0)]*2),RED),ob('bl',sup((cx+.35,0,top+.10),(.11,.11,.15),2,2.4),RED),ob('sp',sup((cx+1.15,.82,1.12),(.13,.1,.1),2,2),CH),ob('spg',sup((cx+1.25,.82,1.12),(.05,.085,.085),2,2),HL)]
def cabx(n,cx,top): return [ob('si',bx((cx+.3,0,top+.11),(.07,.34,.09)),SG,False)]+[ob('sq',bx((-.9+.2*i,s*.775,.955+.055*(i%2)),(.1,.012,.0275)),P['black'],False) for i in range(10) for s in(-1,1)]
def van(n,cx,top): return [ob('vs',bx((-1.15,s*.872,1.32),(.95,.008,.20)),P['bone'],False) for s in(-1,1)]
which=sys.argv[1] if len(sys.argv)>1 else 'all'; t=time.time()
car('saloon','black'); print('one',time.time()-t,flush=True)
car('coupe','oxblood',L=5.5,wb=(1.72,-1.62),hood=(1.15,.50,.58),cab=(-.95,1.05,.68,.56),tail=(-1.75,1.05),wins=1,wing=(1.1,1.15))
car('police','black','bone',cab=(-.5,1.3,.73,.74),extra=police)
car('cab','amber','black',cab=(-.6,1.38,.74,.80),extra=cabx)
car('sedan2','bottle',L=4.9,cab=(-.5,1.25,.72,.68),wins=2)
car('van','navy',L=5.3,wb=(1.6,-1.65),cab=(.15,.95,.74,.88),wins=1,box=((-1.15,0,1.18),(1.5,.86,.82),5,3.2),extra=van)
bpy.ops.wm.save_as_mainfile(filepath=S+'cars.blend'); print('all',time.time()-t, {c.name:sum(len(o.data.polygons) for o in c.objects) for c in bpy.data.collections})
