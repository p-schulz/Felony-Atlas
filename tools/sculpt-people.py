#!/usr/bin/env python3
"""Sculpts heads and hands of the people with Blender's Python module (pip install bpy==5.3.1 scipy pillow, no window, no Blender needed):
    python3 tools/sculpt-people.py [head] [hand] [body]       about four minutes, half a minute without the body
Head and hand are two scans (tools/take-scans.py, CC0), pulled onto our landmarks: eyes, brows, nose and lips where the faces are
painted and the shader moves them, skull and neck on the form of smooth solids below, for which hair, hats and collars are made,
fingers on the lines the bones bend them on. Folds and nails are cut into the hand. Blender rounds the result, reduces it (most
triangles stay at eyes, nose and mouth), unwraps the result and bakes what got lost into a normal map. Results, kept in the repository so that build-people.py works without
Blender: tools/sculpt/<head|hand>_<hero|near>.npz and godot/assets/textures/people_bumps.webp (above half a head and a hand, below
the folds of clothes: a cloth simulation over the body).
"""
import importlib.util, sys, time
from pathlib import Path
import numpy as np, bpy, bmesh
import scipy.sparse as sp, scipy.sparse.csgraph as cg
ROOT = Path(__file__).resolve().parent
_s = importlib.util.spec_from_file_location("build_people", ROOT / "build-people.py"); bp = importlib.util.module_from_spec(_s); _s.loader.exec_module(bp)
A, join, cut, egg, rod, ball, step, norm, skull, bell = bp.A, bp.join, bp.cut, bp.egg, bp.rod, bp.ball, bp.step, bp.norm, bp.skull, bp.bell
SIZE = 1024

# ---------- the head, seen from its centre: x ahead, y left, z up ----------
EYE=A([.0655,.0315,.004])
def arc(q,pts):                                   # points with a radius each
    return np.min([rod(q,a[:3],b[:3],a[3],b[3]) for a,b in zip(pts,pts[1:])],0)
def curve(pts,n=5):                               # rounds a line of points off (Catmull-Rom)
    p=A(pts,float); p=np.concatenate([[2*p[0]-p[1]],p,[2*p[-1]-p[-2]]]); o=[]
    for i in range(1,len(p)-2):
        for t in np.arange(n)/n: o.append(.5*(2*p[i]+(p[i+1]-p[i-1])*t+(2*p[i-1]-5*p[i]+4*p[i+1]-p[i+2])*t*t+(3*p[i]-p[i-1]-3*p[i+1]+p[i+2])*t**3))
    return A(o+[p[-2]])
def lid_line(y,up):                               # height of the edge of a lid, as tools/paint-people.py draws the eye
    e=y-.0315; t=np.clip(e/.0149,-1,1); a=np.abs(t)
    return .004+.045*e+(.0066*(1-a**2.3)*(1+.12*t) if up else -.0047*(1-a**2)*(1+.25*t))
UP=curve([(.0942,0,-.0625,.0032),(.0938,.0050,-.0607,.0036),(.0880,.0135,-.0615,.0031),(.0790,.0222,-.0626,.0014)])
LOW=curve([(.0915,0,-.0708,.0052),(.0893,.0085,-.0702,.0049),(.0838,.0155,-.0676,.0034),(.0785,.0218,-.0634,.0014)])
GAP=curve([(.0995,0,-.0660,.0008),(.0980,.0055,-.0652,.0008),(.0900,.0145,-.0642,.0008),(.0812,.0225,-.0625,.0005)])
HELIX=curve([(.0040,.0010,-.0010,.0018),(.0105,.0010,.0070,.0022),(.0090,.0030,.0190,.0026),(-.0010,.0050,.0262,.0028),(-.0115,.0055,.0205,.0028),(-.0160,.0050,.0080,.0027),(-.0145,.0040,-.0060,.0024),(-.0075,.0020,-.0175,.0022)])
ANTI=curve([(.0020,.0010,.0165,.0018),(-.0060,.0025,.0120,.0024),(-.0092,.0030,.0020,.0024),(-.0070,.0025,-.0085,.0024),(.0010,.0020,-.0145,.0026),(.0075,.0020,-.0120,.0024)])
def ear(q):
    c=q-A([-.0110,.0775,-.0005]); ca,sa=np.cos(.22),np.sin(.22)
    c=np.stack([c[...,0]*ca+c[...,2]*sa,c[...,1]+.30*np.minimum(0,c[...,0]-.006),c[...,2]*ca-c[...,0]*sa],-1)       # leans back, stands off behind
    e=egg(c,(-.0025,-.0005,.0030),(.0150,.0036,.0250)); e=join(e,egg(c,(.0020,.0005,-.0200),(.0078,.0034,.0088)),.004)
    e=cut(e,egg(c,(-.0010,.0050,-.0030),(.0072,.0062,.0090)),.0025)
    e=join(e,arc(c,HELIX),.0018); e=join(e,arc(c,ANTI),.0022)
    return join(e,egg(c,(.0100,.0015,-.0030),(.0034,.0036,.0052)),.003)
def head(p):
    q=p.copy(); q[...,1]=np.sqrt(p[...,1]**2+.0025**2); y,z=q[...,1],q[...,2]
    d=join(skull(p),egg(p,(.020,0,-.030),(.064,.058,.082)),.03)
    d=join(d,egg(p,(.034,0,-.072),(.048,.040,.034)),.025)
    d=join(d,rod(q,(-.006,.0545,-.020),(.000,.0425,-.058),.009,.0090),.030)           # the jaw goes down
    d=join(d,rod(q,(.000,.0425,-.058),(.060,.0125,-.0985),.0090,.0095),.026)          # and forward
    d=join(d,egg(p,(.0775,0,-.0985),(.0130,.0165,.0120)),.014)                        # chin
    d=join(d,egg(q,(.0500,.0385,-.0215),(.0250,.0235,.0230)),.022)                    # cheek
    d=join(d,egg(q,(.0470,.0310,-.0480),(.0310,.0230,.0300)),.020)
    d=join(d,egg(p,(.052,0,.052),(.034,.050,.036)),.03)                               # forehead
    d=join(d,rod(q,(.0790,.0100,.0225),(.0700,.0400,.0270),.0070,.0060),.014)         # brow
    d=join(d,rod(p,(-.02,0,-.05),(-.034,0,-.14),.048,.048),.03)
    d=cut(d,egg(q,(.046,.0850,.036),(.034,.0115,.026)),.020)                          # temple
    # Socket, ball and lids: the edge of the upper lid lies over the ball, a fold above it.
    d=cut(d,egg(q,(.0900,.0305,.0060),(.0165,.0185,.0115)),.010)
    b=egg(q,EYE,(.0136,.0176,.0133)); shell=egg(q,EYE,(.0147,.0187,.0144))
    top,low=lid_line(y,1),lid_line(y,0); hole=np.maximum(np.maximum(z-top,low-z),np.abs(y-.0315)-.0149)
    d=join(d,egg(q,EYE,(.0118,.0160,.0118)),.006); d=join(d,shell,.0035)
    fold=np.sqrt((z-top-.0046-.0006*np.sin(np.pi*np.clip((y-.016)/.031,0,1)))**2+np.maximum(0,np.abs(y-.0320)-.0130)**2+np.minimum(0,p[...,0]-.055)**2)+.0007
    d=cut(d,fold,.0034)
    d=cut(d,np.maximum(np.maximum(hole,-b),shell-.002),.0008)
    # Nose: a bridge with sides that run into the cheeks, a round tip, wings, nostrils.
    d=join(d,rod(p,(.0750,0,.0200),(.0980,0,-.0185),.0068,.0080),.008)
    d=join(d,rod(q,(.0700,.0055,.0120),(.0840,.0095,-.0250),.0060,.0085),.010)
    d=join(d,egg(p,(.1015,0,-.0245),(.0098,.0096,.0078)),.008)
    d=join(d,egg(q,(.0900,.0118,-.0285),(.0112,.0058,.0068)),.0070)
    d=join(d,rod(p,(.1015,0,-.0275),(.0890,0,-.0360),.0040,.0038),.006)
    d=cut(d,egg(q,(.0950,.0070,-.0350),(.0060,.0032,.0030)),.002)
    d=cut(d,arc(q,[(.0865,.0192,-.0350,.0002),(.0855,.0195,-.0290,.0004),(.0885,.0168,-.0225,.0001)]),.004)      # behind the wing
    # Mouth
    d=join(d,egg(p,(.0665,0,-.0620),(.0240,.0300,.0220)),.014)
    d=join(d,arc(q,UP),.0035); d=join(d,arc(q,LOW),.0045)
    d=cut(d,arc(q,GAP),.0016)
    d=cut(d,rod(p,(.0985,0,-.0420),(.0985,0,-.0555),.0016,.0026),.005)                # the furrow above the lip
    d=cut(d,rod(q,(.0975,0,-.0845),(.0880,.0130,-.0840),.0050,.0035),.010)
    lips=step(.0215,.0170,y)*step(-.0790,-.0755,z)*step(-.0580,-.0605,z)*step(.075,.080,p[...,0])
    d=d+.00016*lips*np.sin(y*2300+9*np.sin(y*310)+60*z)                               # creases of the lips
    return join(d,ear(q),.0040)
def axes(c):
    D=bp.dense
    return [D(-.13,.13,c*2.6,[(.060,.115,c),(-.032,.006,c*1.2)]),D(-.11,.11,c*2.2,[(-.052,.052,c),(-.094,-.068,c*1.2),(.068,.094,c*1.2)]),D(-.145,.145,c*2.6,[(-.0705,-.0610,c*.6),(-.090,.022,c),(-.090,.034,c*1.2)])]

# ---------- the hand: along the fingers, toward the thumb, out of the palm ----------
def flat(p,pts):                                  # distance to a line on the palm, seen from above
    P=[A([a,b,0.]) for a,b in pts]; q=p*A([1,1,0]); return np.min([rod(q,a,b,0) for a,b in zip(P,P[1:])],0)
LIFE,MIND,HEART=[(.000,.006),(.014,.004),(.032,.007),(.050,.017),(.060,.034)],[(.059,.034),(.052,.016),(.042,-.004),(.034,-.024)],[(.078,.014),(.066,.002),(.059,-.014),(.058,-.032)]
def hand(p):
    d=bp.hand(p,True); z=p[...,2]; palm,back=step(.001,.006,z),step(-.001,-.006,z)
    for k in range(4):                            # pads, folds inside the joints, wrinkles on the knuckles, tendons
        F,r=bp.finger_line(k),bp.FINGERS[k][4]
        for a,b,s in ((F[0],F[1],.62),(F[1],F[2],.58),(F[2],F[3],.66)): d=join(d,egg(p,(a+b)/2*(1 if s<.65 else 1)-(b-a)*.04+A([0,0,r*.30]),((norm(b-a))*.36,r*.72,r*.62)),.0035)
        near=step(r*1.9,r*1.4,np.min([rod(p,F[i],F[i+1],0) for i in range(3)],0))
        for J,u,w,deep in ((F[0]+(F[1]-F[0])*.16,F[1]-F[0],.0011,.0009),(F[1],F[2]-F[0],.0010,.0010),(F[2],F[3]-F[1],.0009,.0008)):
            u=u/norm(u); a=(p-J)@u; n=np.cross(u,A([0,1,0])); up=(p-J)@n; up=up if n[2]>0 else -up
            d=d+.55*deep*bell(a-.0006*np.sin(p[...,1]*900+k),w*1.5)*step(-.001,.004,up)*near
            if deep>.00095:
                for o in (-.0034,-.0012,.0012,.0034): d=d+.00026*bell(a-o-.16*np.abs((p-J)[...,1])*np.sign(o),.0008)*step(.001,-.004,up)*near
        w,x=bp.FINGERS[k][:2]; d=d-.0008*step(.002,.030,p[...,0])*bell(rod(p*A([1,1,0]),A([-.004,w*.35,0]),A([x-.010,w,0]),0),.0026)*back*step(x+.004,x-.012,p[...,0])
    T=bp.THUMB
    for J,u in ((T[1],T[2]-T[0]),(T[2],T[3]-T[1])):
        u=u/norm(u); near=step(.019,.014,norm(p-J))
        for o in (-.0022,0,.0022): d=d+.00025*bell((p-J)@u-o,.0009)*near
    for L,deep in ((LIFE,.0013),(MIND,.0010),(HEART,.0011)): l=flat(p,L); d=d+.6*deep*bell(l,.0016)*palm*step(.003,.012,norm((p-A([*L[-1],0]))[...,:2]))*step(.003,.014,norm((p-A([*L[0],0]))[...,:2]))
    for o in (-.012,-.0085): d=d+.0004*bell(p[...,0]-o,.0012)*palm          # the wrist
    return d

# ---------- from a form to triangles ----------
def slope(f,P,e=.0003):
    g=np.stack([f(P+d)-f(P-d) for d in np.eye(3)*e],-1); return g/np.maximum(np.sqrt((g*g).sum(-1)),1e-9)[:,None]
def pull(f,P,k=3,c=.002):
    for _ in range(k): P=P-np.clip(f(P),-c,c)[:,None]*slope(f,P)
    return P
def quad_split(P,T):
    E=np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]); E.sort(1); u,i=np.unique(E,axis=0,return_inverse=True); i=i.reshape(-1); n=len(T); m=len(P)+i.reshape(3,n).T
    Q=np.concatenate([P,(P[u[:,0]]+P[u[:,1]])/2]); a,b,c=T.T; x,y,z=m.T
    return Q,np.concatenate([np.stack(k,1) for k in ((a,x,z),(x,b,y),(z,y,c),(x,y,z))])
def mesh(name,P,T,N=None):
    m=bpy.data.meshes.new(name); m.from_pydata(P.tolist(),[],T.tolist()); m.validate(); m.shade_smooth(); o=bpy.data.objects.new(name,m); bpy.context.scene.collection.objects.link(o); return o
def arr(o):
    m=o.data; m.calc_loop_triangles(); P=np.empty(len(m.vertices)*3); m.vertices.foreach_get('co',P); T=np.empty(len(m.loop_triangles)*3,int); m.loop_triangles.foreach_get('vertices',T); return P.reshape(-1,3),T.reshape(-1,3)
def shade(f,P,N):                                 # how soon the outside is met again
    ao=np.ones(len(P))
    for r in (.012,.025,.05): ao-=.9*np.clip(r-f(P+N*r),0,r)/r/3
    return np.clip(ao,.25,1)
# ---------- a scanned head on our landmarks ----------
def ball_at(y,z,more=0.):                         # the front of the eyeball
    return EYE[0]+(.0136+more)*np.sqrt(np.clip(1-((np.abs(y)-EYE[1])/.0176)**2-((z-EYE[2])/.0133)**2,0.,1))
def visible(P,T,X,N,n=48,far=.4):                 # how much of the sky a point sees
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    t=BVHTree.FromPolygons(P.tolist(),T.tolist()); i=np.arange(n)+.5; z=1-i/n; a=i*2.399963; D=np.stack([np.sqrt(1-z*z)*np.cos(a),np.sqrt(1-z*z)*np.sin(a),z],1); o=np.zeros(len(X))
    for k,(x,m) in enumerate(zip(X,N)):
        u=np.cross(m,[1,0,0] if abs(m[0])<.8 else [0,1,0]); u/=np.sqrt(u@u); R=D@np.stack([u,np.cross(m,u),m]); s=Vector(x+m*3e-4)
        o[k]=sum(D[j,2]*(t.ray_cast(s,Vector(d),far)[0] is None) for j,d in enumerate(R))/D[:,2].sum()
    return o
def normals(P,T):
    n=np.zeros_like(P); w=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); [np.add.at(n,T[:,i],w) for i in range(3)]; return n/np.maximum(norm(n),1e-12)[:,None]
def tri(F): four=F[:,3]>=0; return np.concatenate([F[:,:3],F[four][:,[0,2,3]]])
def scanned_head():
    """The head of tools/take-scans.py: moved so that lids, nose, mouth and chin are where the faces are painted and the shader
    blinks and talks; skull and neck go onto the form above, for which hair, hats and collars are made. Returns points and triangles."""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    from scipy.interpolate import RBFInterpolator
    z=np.load(ROOT/'sculpt/scan_head.npz'); E=z['E']; k=.063/(E[0]-E[1])[1]; P=(z['P']-E.mean(0))*k+A([.0690,0,.004]); F=z['F']; T=tri(F)
    from scipy.spatial import cKDTree
    d,j=cKDTree(P).query(P*A([1,-1,1])); print('  halves differ by',np.percentile(d,[50,99,100])); P=np.where((d<.004)[:,None]&(j[j]==np.arange(len(P)))[:,None],(P+P[j]*A([1,-1,1]))/2,P)      # the same on both sides
    t=BVHTree.FromPolygons(P.tolist(),T.tolist())
    def x(y,h): r=t.ray_cast(Vector((.3,y,h)),Vector((-1,0,0))); return r[0][0] if r[0] else -1.
    src,dst=[],[]
    def put(a,b): src.append(a); dst.append(b)
    # The rim of the lids: where the eyeball of the scan begins to show.
    c,r=A([.0690,.0315,.004]),.0119*k; shows=lambda y,h: np.hypot(y-c[1],h-c[2])<r*.985 and x(y,h)<c[0]+np.sqrt(r*r-(y-c[1])**2-(h-c[2])**2)-.0006
    ys=np.arange(.018,.047,.0004); hs=np.arange(.018,-.014,-.0003); rim=[(y,h[0],h[-1]) for y in ys for h in [[h for h in hs if shows(y,h)]] if len(h)>1]; rim=A(rim); a,b=rim[0,0],rim[-1,0]; print('  eye of the scan',a,b,rim[:,1].max(),rim[:,2].min())
    for q in np.linspace(.03,.97,11):
        y=a+(b-a)*q; n=np.abs(rim[:,0]-y).argmin(); y2=.0315+(q*2-1)*.0146
        for up in (1,0):
            h=rim[n,1 if up else 2]; h2=float(lid_line(A(y2),up)); s=(h+(.0003 if up else -.0003)); put([y and x(y,s+(.0004 if up else -.0004)),y,s],[ball_at(y2,h2,.0010),y2,h2])
    # A line of points on the skin from there to there, moved in height and to the side only (dx: ahead).
    def skin(y,h,y2,h2,dx=0.): X=x(y,h); put([X,y,h],[X+dx,y2,h2])
    for y in (0,.010,.020,.032,.044): skin(y,.0215,y,.0225,.002)                                              # brow
    skin(.032,.0135,.0325,.0150); skin(.022,.0130,.0220,.0145); skin(.042,.0120,.0425,.0130)                   # above the lid
    skin(.032,-.0100,.032,-.0125); skin(.022,-.0100,.0215,-.0120); skin(.043,-.0080,.0435,-.0095)              # below the eye
    skin(0,-.0300,0,-.0272,.0010); skin(.0070,-.0300,.0060,-.0274); skin(0,-.0400,0,-.0395,-.0045); skin(.0165,-.0340,.0143,-.0325,.0010); skin(.0170,-.0270,.0146,-.0262,.0010); skin(0,-.0480,0,-.0480,-.0040); skin(0,.004,0,.004,.001); skin(0,-.0150,0,-.0130,.0010); skin(.008,-.0150,.0068,-.0130,.001)
    for y,y2,h2 in ((0,0,-.0660),(.008,.0075,-.0655),(.016,.0145,-.0643),(.0245,.0222,-.0628)): skin(y,-.0668,y2,h2,-.0035*(1-y/.03))      # between the lips
    skin(0,-.0605,0,-.0602,-.0035); skin(0,-.0735,0,-.0728,-.0020); skin(.010,-.0735,.0095,-.0722); skin(0,-.0800,0,-.0800); skin(0,-.0950,0,-.0950,.0035); skin(.012,-.0950,.0120,-.0950,.0030); skin(0,-.1040,0,-.1045,.0055); skin(.012,-.1040,.0120,-.1040,.0045)
    for y,h in ((.030,-.045),(.045,-.030),(.045,-.060),(.030,-.080),(.056,-.010),(.060,-.045)): skin(y,h,y*(.985),h)
    # Skull and neck: many points, each to the nearest place on the old form. Not the ears.
    N=normals(P,T); y=np.abs(P[:,1]); ears=(y>.066)&(np.abs(P[:,2]+.002)<.040)&(P[:,0]>-.040)&(P[:,0]<.015)
    on=((P[:,2]>.052)|(P[:,0]<-.045)|((P[:,2]<-.104)&(P[:,0]<.045)))&~ears&(P[:,2]>-.165)&((P[:,2]>-.1)|(y<.078)); I=np.where(on)[0]; rng=np.random.default_rng(3); keep=[]
    for i in rng.permutation(I):
        if all(norm(P[i]-P[j])>.017 for j in keep): keep.append(i)
    Q=pull(head,P[keep],14,.004)
    for i,q in zip(keep,Q): put(P[i],q)
    for s in (1,-1): put([-.022,.074*s,-.002],[-.020,.0725*s,-.001]); put([-.012,.074*s,-.020],[-.010,.0720*s,-.020])      # where the ears grow
    src,dst=A(src),A(dst); m=src[:,1]>1e-4; m[-len(keep)-4:]=False
    src,dst=np.concatenate([src,src[m]*A([1,-1,1])]),np.concatenate([dst,dst[m]*A([1,-1,1])]); _,u=np.unique(np.round(src,5),axis=0,return_index=True)
    P=P+RBFInterpolator(src[u],(dst-src)[u],kernel='thin_plate_spline',smoothing=2e-7)(P)
    # What nobody sees from outside goes: the inside of the mouth and behind the lids.
    seen=visible(P,T,P,normals(P,T),24,.25)>0; near=head(P)<.012; F=F[(seen[F]&(F>=0)).any(1)&((P[:,2]>-.09)|near)[F[:,:3]].all(1)&(P[F[:,:3]][...,2]>-.160).all(1)]; u,i=np.unique(np.maximum(F,0),return_inverse=True); i=i.reshape(F.shape); P=P[u]; F=np.where(F<0,-1,i)
    P,T=rounder(P,F,2)
    low=P[:,2]<-.1435; P[low,2]=-.1435; T=T[~low[T].all(1)]; u,i=np.unique(T,return_inverse=True); P,T=P[u],i.reshape(-1,3)
    # The eyeballs: ours, on which the shader paints.
    n=40; g=np.linspace(-1,1,n); gy,gz=np.meshgrid(g,g,indexing='ij'); y,h=.0315+gy.ravel()*.0170,.0045+gz.ravel()*.0095; B=np.stack([ball_at(y,h),y,h],1); i=np.arange(n*n).reshape(n,n); a,b,c,d=i[:-1,:-1].ravel(),i[1:,:-1].ravel(),i[1:,1:].ravel(),i[:-1,1:].ravel(); t=np.concatenate([np.stack([a,b,c],1),np.stack([a,c,d],1)])
    for s in (1,-1): T=np.concatenate([T,(t if s>0 else t[:,::-1])+len(P)]); P=np.concatenate([P,B*A([1,s,1])])
    # Between the lips, which the jaw parts: a sheet behind them, for the teeth the shader paints.
    t=BVHTree.FromPolygons(P.tolist(),T.tolist()); hs=np.linspace(-.0735,-.0585,31); ys=np.linspace(-.0225,.0225,31); d=A([min(x(abs(y),h) for h in hs) for y in ys])-.0012; d=np.minimum(d,np.minimum(np.r_[d[1:],9],np.r_[9,d[:-1]]))
    n,m=len(ys),13; h=np.linspace(-.0725,-.0590,m); B=np.stack([np.repeat(d,m),np.repeat(ys,m),np.tile(h,n)],1); i=np.arange(n*m).reshape(n,m); a,b,c,e=i[:-1,:-1].ravel(),i[1:,:-1].ravel(),i[1:,1:].ravel(),i[:-1,1:].ravel()
    T=np.concatenate([T,np.concatenate([np.stack([a,b,c],1),np.stack([a,c,e],1)])+len(P)]); P=np.concatenate([P,B]); return P,T
def rounder(P,F,levels):
    bpy.ops.wm.read_factory_settings(use_empty=True); me=bpy.data.meshes.new('s'); me.from_pydata(P.tolist(),[],[[int(v) for v in f if v>=0] for f in F]); me.validate(); o=bpy.data.objects.new('s',me); bpy.context.scene.collection.objects.link(o)
    d=o.modifiers.new('s','SUBSURF'); d.levels=levels; return arr(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
def wrinkles(p):                                  # how deep the skin of a hand is cut in: folds, wrinkles, lines, nails
    z=p[...,2]; palm=step(.001,.006,z); o_=np.zeros(len(p)); D=[np.min([rod(p,F[i],F[i+1],0) for i in range(3)],0) for F in map(bp.finger_line,range(4))]
    for k in range(4):
        F,r=bp.finger_line(k),bp.FINGERS[k][4]; near=step(r*1.9,r*1.4,D[k])*(D[k]<=np.min(D,0)+1e-9)
        for J,u,w,deep in ((F[0]+(F[1]-F[0])*.36,F[1]-F[0],.0010,.0007),(F[1],F[2]-F[0],.0009,.0008),(F[2],F[3]-F[1],.0008,.0007)):
            u=u/norm(u); a=(p-J)@u; n=np.cross(u,A([0,1,0])); up=(p-J)@n; up=up if n[2]>0 else -up
            o_+=.45*deep*bell(a-.0004*np.sin(p[...,1]*500+k),w*1.4)*step(-.001,.004,up)*near
            if J is not F[0] and deep!=.0007 or w==.0008:
                for o in (-.0034,-.0012,.0012,.0034): o_+=.00026*bell(a-o-.16*np.abs((p-J)[...,1])*np.sign(o),.0008)*step(.001,-.004,up)*near
    T=bp.THUMB
    for J,u in ((T[1],T[2]-T[0]),(T[2],T[3]-T[1])):
        u=u/norm(u); near=step(.019,.014,norm(p-J))
        for o in (-.0022,0,.0022): o_+=.00025*bell((p-J)@u-o,.0009)*near
    for L,deep in ((LIFE,.0011),(MIND,.0009),(HEART,.0009)): l=flat(p,L); o_+=.6*deep*bell(l,.0014)*palm*step(.003,.012,norm((p-A([*L[-1],0]))[...,:2]))*step(.003,.014,norm((p-A([*L[0],0]))[...,:2]))
    for a,b,r,up in bp.NAILS:
        u=(b-a)/norm(b-a); up=up-u*(up@u); up/=norm(up); s=np.cross(u,up); n=p-(b-u*.0085); a,c,h=n@u,n@s,n@up; k=(np.abs(a/.0058)**3+np.abs(c/(.70*r))**3)**(1/3); on=step(.05*r,.25*r,h)*(np.abs(a)<.012)
        o_+=on*(.0005*bell(k-1.13,.14)-.00025*step(1.06,.94,k)); 
    return o_
def scanned_hand():
    """The hand of tools/take-scans.py: every finger laid along the line our bones bend it on, the wrist onto the end of the
    arm; folds, lines and nails cut in."""
    from scipy.interpolate import RBFInterpolator
    z=np.load(ROOT/'sculpt/scan_hand.npz'); P,F=z['P'].astype(float),z['F']; P=np.stack([-P[:,2],P[:,1],-P[:,0]],1); P-=P.mean(0); F=np.where(F[:,3:]>=0,F[:,::-1],np.c_[F[:,2::-1],F[:,3]]); T=tri(F)
    E=np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]); g=sp.coo_matrix((norm(P[E[:,0]]-P[E[:,1]]),(E[:,0],E[:,1])),shape=(len(P),)*2).tocsr(); src,dst=[],[]
    # index, middle, ring, little finger, thumb: the end, and how far it is from there to the knuckle
    for k,(end,long) in enumerate((((.1026,.0414,.0083),.077),((.1179,.0111,.0096),.080),((.1078,-.0214,.0148),.076),((.0799,-.0598,.0160),.061),((.0265,.0793,.0207),.055))):
        i=norm(P-A(end)).argmin(); d=cg.dijkstra(g,False,i); a=np.arange(.006,long+.004,.004); C=A([P[(d>=q-.003)&(d<q+.003)].mean(0) for q in a]); c=[np.polyfit(np.r_[0,a],np.r_[P[i,j],C[:,j]],4,w=np.r_[3,np.ones(len(a))]) for j in range(3)]
        L=bp.finger_line(k) if k<4 else bp.THUMB[1:]; L=L[::-1]; ls=np.r_[0,np.cumsum([norm(q-w) for q,w in zip(L,L[1:])])]; m=(d>.006)&(d<.016); up=A([0,0,-1.])
        if k==4: t=P[i]-P[m].mean(0); t/=norm(t); q=P[m]-P[m].mean(0); q=q-(q@t)[:,None]*t; up=np.linalg.svd(q)[2][1]; up*=-np.sign(up[2]); print('  nail of the thumb',up)
        for q in np.linspace(.13,1,9):
            x=A([np.polyval(j,q*long) for j in c]); t=-A([np.polyval(np.polyder(j),q*long) for j in c]); t/=norm(t); e=np.interp(q*long,(0,.02,long),(.002,.022,ls[-1])); y=A([np.interp(e,ls,A(L)[:,j]) for j in range(3)]); v=A([np.interp(e-.006,ls,A(L)[:,j])-np.interp(e+.006,ls,A(L)[:,j]) for j in range(3)]); v/=norm(v)
            for w,(o,U) in enumerate(((x,t),(y,v))):
                n=(up if w==0 or k<4 else A([-.05,.62,-.78])); n=n-U*(n@U); n/=norm(n); s=np.cross(U,n); R=.008*(1 if w==0 else .97); (src if w==0 else dst).extend([o,o+n*R,o-n*R,o+s*R,o-s*R])
    for x in (-.018,.004,.024):
        for y in (-.028,0,.026):
            for h in (-.012,.010): q=A([x,y,h]); src.append(q); dst.append(q*A([1.02,.90,.95])+A([.047,.0060,.0050]))
    rng=np.random.default_rng(3); keep=[]; w=P[(P[:,0]>-.085)&(P[:,0]<-.046)]; mid=w.mean(0)
    for q in w[rng.permutation(len(w))]:
        if all(norm(q-j)>.012 for j in keep): keep.append(q)
    G=A(keep)*A([1.02,.9,.9])+A([.047,0,0]); G[:,1:]-=mid[1:]*.9; G=pull(hand,G,14,.003); src=np.concatenate([src,keep]); dst=np.concatenate([dst,G])
    P=P+RBFInterpolator(src,dst-src,kernel='thin_plate_spline',smoothing=1e-7)(P); F=F[(P[F[:,:3]][...,0]>-.040).all(1)]; u,i=np.unique(np.maximum(F,0),return_inverse=True); P,T=rounder(P[u],np.where(F<0,-1,i.reshape(F.shape)),3)
    low=P[:,0]<-.029; P[low,0]=-.029; T=T[~low[T].all(1)]; u,i=np.unique(T,return_inverse=True); P,T=P[u],i.reshape(-1,3); N=normals(P,T); print('  hand',P.min(0),P.max(0)); return P-N*wrinkles(P)[:,None],T
def fine(what):
    return scanned_head() if what=='head' else scanned_hand()
def keep(what,p):                                 # where triangles are worth most
    x,y,h=p.T; y=np.abs(y)
    if what=='hand': return .5*(x>.055)+.1
    e=y-.0315; w=np.exp(-((np.hypot(e/1.3,h-.005)/.014)**4))*(x>.04); w=np.where((np.hypot(e/.0125,(h-.004-.045*e)/.0052)<.8)&(x>.06),.12,w)
    w=w+.9*np.exp(-((np.hypot(y/1.3,h+.065)/.018)**4))*(x>.05)+.55*np.exp(-((np.hypot(y,h+.028)/.02)**4))*(x>.05)+.25*(y>.066)*(np.abs(h)<.035)*(np.abs(x+.01)<.03)
    return np.maximum(w,.14*(x>.03))*(1-.98*(h>.055))
def light(what,P,T,target,bake):
    """Reduced to `target` triangles (of half a head), with its place on the picture."""
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; high=mesh('high',P,T)
    low=high.copy(); low.data=high.data.copy(); low.name='low'; sc.collection.objects.link(low)
    if what=='head':                              # one half: the other is its mirror, and shares the picture
        b=bmesh.new(); b.from_mesh(high.data); bmesh.ops.bisect_plane(b,geom=b.verts[:]+b.edges[:]+b.faces[:],dist=1e-6,plane_co=(0,0,0),plane_no=(0,1,0),clear_inner=True); b.to_mesh(low.data); b.free()
    bpy.context.view_layer.objects.active=low; low.select_set(True); me=low.data
    p,_=arr(low); g=low.vertex_groups.new(name='w')
    for i,v in enumerate(np.round(np.clip(1-keep(what,p),0,1),2)): g.add([i],float(v),'REPLACE')      # 1: may go
    me.calc_loop_triangles(); m=low.modifiers.new('d','DECIMATE'); m.ratio=target/len(me.loop_triangles); m.vertex_group='w'; m.vertex_group_factor=2.0; m.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier='d'); me=low.data; me.shade_smooth(); picture=None
    if what=='head':                              # in the middle the other half counts too, also for the picture
        n={}; [n.__setitem__(k,n.get(k,0)+1) for f in me.polygons for k in f.edge_keys]
        for v in {i for k,c in n.items() if c==1 for i in k}:
            if abs(me.vertices[v].co.y)<.002: me.vertices[v].co.y=0      # no gaps between the halves
        me.update()
        q=np.empty(len(me.vertices)*3); me.vertices.foreach_get('normal',q); q=q.reshape(-1,3); q[np.abs(arr(low)[0][:,1])<2e-5,1]=0; me.normals_split_custom_set_from_vertices((q/norm(q)[:,None]).tolist())
    if bake:
        if what=='hand':                          # a seam between back and palm
            nz=[q.normal.z for q in me.polygons]; ef={}
            for q in me.polygons:
                for e in q.edge_keys: ef.setdefault(e,[]).append(q.index)
            for e in me.edges: f=ef[e.key]; e.use_seam=bool(len(f)==2 and (nz[f[0]]>0)!=(nz[f[1]]>0))
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.unwrap(method='ANGLE_BASED',margin=.006); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.006); bpy.ops.object.mode_set(mode='OBJECT')
        img=bpy.data.images.new('n',SIZE,SIZE,float_buffer=True); img.colorspace_settings.name='Non-Color'; mt=bpy.data.materials.new('b'); mt.use_nodes=True; nd=mt.node_tree.nodes.new('ShaderNodeTexImage'); nd.image=img; mt.node_tree.nodes.active=nd; me.materials.clear(); me.materials.append(mt)
        sc.render.engine='CYCLES'; sc.cycles.samples=1; high.select_set(True); d=(.0025,.006) if what=='head' else (.0011,.0022)
        bpy.ops.object.bake(type='NORMAL',use_selected_to_active=True,cage_extrusion=d[0],max_ray_distance=d[1],margin=10)
        picture=np.empty(SIZE*SIZE*4,np.float32); img.pixels.foreach_get(picture); picture=picture.reshape(SIZE,SIZE,4)[::-1,:,:3]
        picture=np.where(picture[...,2:]<.6,A([.5,.5,1.]),picture)                      # a ray that hit something else
    P2,T2=arr(low); N=np.empty(len(P2)*3); me.vertices.foreach_get('normal',N); N=N.reshape(-1,3); uv=np.zeros((len(P2),2))
    if bake:                                      # a point on a seam becomes two
        u=np.empty(len(me.loops)*2); me.uv_layers.active.data.foreach_get('uv',u); L=np.empty(len(me.loop_triangles)*3,int); me.loop_triangles.foreach_get('loops',L)
        k=np.concatenate([T2.reshape(-1,1),np.round(u.reshape(-1,2)[L]*8192)],1); k,i=np.unique(k,axis=0,return_inverse=True); o=k[:,0].astype(int); P2,N,T2,uv=P2[o],N[o],i.reshape(-1,3),k[:,1:]/8192; uv[:,1]=1-uv[:,1]
    if what=='head':
        mid=np.abs(P2[:,1])<2e-5; P2[mid,1]=0; N[mid,1]=0; N/=norm(N)[:,None]; n=len(P2); to=np.arange(n); to[~mid]=n+np.arange((~mid).sum()); M=A([1,-1,1])
        P2,N,uv=np.concatenate([P2,P2[~mid]*M]),np.concatenate([N,N[~mid]*M]),np.concatenate([uv,uv[~mid]]); T2=np.concatenate([T2,to[T2][:,::-1]])
    return dict(P=P2.astype(np.float32),N=N.astype(np.float32),T=T2.astype(np.int32),uv=uv.astype(np.float32),ao=np.clip(1.25*visible(P,T,P2,N,48,.06 if what=='head' else .035),.25,1).astype(np.float32)),picture
# ---------- clothes: cloth laid over the body, its folds as a picture ----------
BOX=((-.24,-.66,-.03),(.28,.66,1.62))
def arm_of(P): q=bp.mirror(P); r=q-A([0,.19,bp.SH]); a=r@bp.ARM; return a,norm(r-a[:,None]*bp.ARM)
def off(P):                                       # how far the cloth is off the skin
    a,per=arm_of(P); z=P[...,2]; w=.012+.010*step(.62,.30,z)*step(.08,.16,z)+.006*step(1.25,1.0,z)*step(.95,1.0,z); arm=step(.12,.09,per)*step(.05,.12,a); return w*(1-arm)+arm*(.009+.005*step(.3,.45,a))
def drape(frames=30):
    """A shirt with sleeves and trousers, a little too large, held at neck, belt, cuffs and ankles, falls into folds.
    Gives the points before and the normals after."""
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
    P,N,T,_=bp.net(bp.body,*BOX,.018,1); under=mesh('under',P,T); under.modifiers.new('c','COLLISION'); under.collision.thickness_outer=.003; under.collision.cloth_friction=12
    P,N,T,_=bp.net(lambda p: bp.body(p)-off(p.reshape(-1,3)).reshape(p.shape[:-1]),*BOX,.0105,1); a,per=arm_of(P); z=P[:,2]
    keep=(z>.085)&(z<1.50)&~((per<.12)&(a>.545)); T=T[keep[T].all(1)]; u,i=np.unique(T,return_inverse=True); P,N=P[u],N[u]; T=i.reshape(-1,3); a,per=arm_of(P); z=P[:,2]; on=(per<.12)&(a>.05)
    o=mesh('cloth',P,T); pin=np.maximum.reduce([step(1.455,1.48,z),np.exp(-((z-.955)/.016)**2),step(.105,.092,z),step(.525,.54,a)*on,.10*step(1.36,1.42,z)*(~on)]); g=o.vertex_groups.new(name='pin')
    for k,v in enumerate(np.round(pin,2)):
        if v>0: g.add([k],float(v),'REPLACE')
    m=o.modifiers.new('cloth','CLOTH'); s=m.settings; s.quality=5; s.mass=.25; s.tension_stiffness=s.compression_stiffness=18; s.shear_stiffness=6; s.bending_stiffness=.35; s.vertex_group_mass='pin'; s.pin_stiffness=1; s.shrink_min=-.085; s.air_damping=2
    m.collision_settings.collision_quality=2; m.collision_settings.distance_min=.003; m.point_cache.frame_end=frames; sc.frame_end=frames
    for f in range(1,frames+1): sc.frame_set(f)
    me=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); Q=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',Q); Q=Q.reshape(-1,3)
    E=np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]); E=np.concatenate([E,E[:,::-1]]); k=np.maximum(np.bincount(E[:,0],minlength=len(Q)),1)[:,None]
    def even(v): s=np.zeros_like(v); np.add.at(s,E[:,0],v[E[:,1]]); return .5*v+.5*s/k
    def out(X): n=np.zeros_like(X); w=np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]); [np.add.at(n,T[:,i],w) for i in range(3)]; n/=np.maximum(norm(n),1e-12)[:,None]; return n if (n*N).sum()>0 else -n
    Q=even(Q); hold=np.clip(1-np.maximum(pin,np.exp(-((z-.955)/.030)**2)),0,1)[:,None]; D=(out(Q)-out(even(P)))*hold; return P,N,D*np.minimum(1,.62/np.maximum(norm(D),1e-9))[:,None]
def body():
    from scipy.spatial import cKDTree
    H=SIZE; W=SIZE*2; P0,N0,D=drape()
    P,N,T,ao=bp.net(bp.body,(-.20,-.62,-.03),(.24,.62,1.62),.0160,3); a,per=arm_of(P); T=T[~((a>bp.UPPER+bp.FORE+.012)&(np.abs(P[:,1])>.3))[T].all(1)]; u,i=np.unique(T,return_inverse=True); P,N,ao=P[u],N[u],ao[u]; T=i.reshape(-1,3)
    bpy.ops.wm.read_factory_settings(use_empty=True); o=mesh('low',P,T); me=o.data; bpy.context.view_layer.objects.active=o; o.select_set(True)
    ahead=N[T].mean(1)[:,0]+.35*(P[T].mean(1)[:,0]+.004)/.1>0; ef={}; key=[tuple(sorted((int(f[a]),int(f[b])))) for f in T for a,b in ((0,1),(1,2),(2,0))]
    for n,e in enumerate(key): ef.setdefault(e,[]).append(n//3)
    for e in me.edges: f=ef[tuple(sorted(e.vertices))]; e.use_seam=bool(len(f)==2 and ahead[f[0]]!=ahead[f[1]])
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.unwrap(method='MINIMUM_STRETCH',iterations=80,margin=.004); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
    q=np.empty(len(me.loops)*2); me.uv_layers.active.data.foreach_get('uv',q); k=np.concatenate([T.reshape(-1,1),np.round(q.reshape(-1,2)*8192)],1); k,i=np.unique(k,axis=0,return_inverse=True); v=k[:,0].astype(int); P,N,ao,T,uv=P[v],N[v],ao[v],i.reshape(-1,3),k[:,1:]/8192; uv[:,1]=1-uv[:,1]
    # Every pixel: where it is on the body, which cloth lay there, how that turned; written in the frame the shader finds.
    at,who,tri=[],[],[]
    for n,f in enumerate(T):
        q=uv[f]*A([W,H]); lo=np.floor(q.min(0)-1.5).astype(int); hi=np.ceil(q.max(0)+1.5).astype(int); x,y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1)); g=np.stack([x.ravel(),y.ravel()],1)+.5
        M=np.array([q[1]-q[0],q[2]-q[0]]).T
        if abs(np.linalg.det(M))<1e-9: continue
        b=np.linalg.solve(M,(g-q[0]).T).T; b=np.concatenate([1-b.sum(1,keepdims=True),b],1); ok=(b>-.9/np.sqrt(abs(np.linalg.det(M))+1)).all(1)&(x.ravel()>=0)&(y.ravel()>=0)&(x.ravel()<W)&(y.ravel()<H); at.append(np.stack([y.ravel(),x.ravel()],1)[ok]); who.append(b[ok]); tri.append(np.full(ok.sum(),n))
    at,who,tri=map(np.concatenate,(at,who,tri)); o=np.argsort(who.min(1)); at,who,tri=at[o],who[o],tri[o]      # what lies inside wins
    p=(P[T[tri]]*who[...,None]).sum(1); n=(N[T[tri]]*who[...,None]).sum(1); n/=norm(n)[:,None]
    d,i=cKDTree(np.concatenate([P0,N0*.06],1)).query(np.concatenate([p,n*.06],1),k=6); w=1/(d+.004)**2; w/=w.sum(1,keepdims=True); m=n+(D[i]*w[...,None]).sum(1)*step(.05,.03,d[:,0])[:,None]; m/=norm(m)[:,None]
    e1,e2=P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]; s1,s2=uv[T[:,1]]-uv[T[:,0]],uv[T[:,2]]-uv[T[:,0]]; s1,s2=s1*A([2,1]),s2*A([2,1]); det=s1[:,0]*s2[:,1]-s1[:,1]*s2[:,0]; det=np.where(np.abs(det)<1e-12,1e-12,det)[:,None]
    tu=(e1*s2[:,1:]-e2*s1[:,1:])/det; tv=-(e2*s1[:,:1]-e1*s2[:,:1])/det; tu,tv=tu[tri],tv[tri]; tu-=n*(tu*n).sum(1,keepdims=True); tv-=n*(tv*n).sum(1,keepdims=True); tu/=np.maximum(norm(tu),1e-9)[:,None]; tv/=np.maximum(norm(tv),1e-9)[:,None]
    pic=np.full((H,W,3),(.5,.5,1.)); pic[at[:,0],at[:,1]]=np.stack([(m*tu).sum(1),(m*tv).sum(1),np.maximum((m*n).sum(1),0)],1)*.5+.5
    return dict(P=P.astype(np.float32),N=N.astype(np.float32),T=T.astype(np.int32),uv=uv.astype(np.float32),ao=ao.astype(np.float32)),pic
def main(todo):
    from PIL import Image
    file=ROOT.parent/'godot/assets/textures/people_bumps.webp'; sheet=np.full((SIZE*2,SIZE*2,3),(128,128,255),np.uint8)
    if file.exists(): q=np.array(Image.open(file).convert('RGB')); sheet[:len(q)]=q
    for i,(what,hero,near) in enumerate((('head',6500,1900),('hand',4200,1000))):
        if what not in todo: continue
        t=time.time(); P,T=fine(what); print(what,len(T),round(time.time()-t))
        for name,n in (('hero',hero),('near',near)):
            q,picture=light(what,P,T,n,name=='hero'); np.savez_compressed(ROOT/'sculpt'/f'{what}_{name}.npz',**q); print(' ',name,len(q['P']),len(q['T']))
            if picture is not None: sheet[:SIZE,SIZE*i:SIZE*(i+1)]=np.clip(picture*255+.5,0,255)
        Image.fromarray(sheet).save(file,lossless=True)
    if 'body' in todo:
        t=time.time(); q,picture=body(); np.savez_compressed(ROOT/'sculpt'/'body_hero.npz',**q); sheet[SIZE:]=np.clip(picture*255+.5,0,255); Image.fromarray(sheet).save(file,lossless=True); print('body',len(q['T']),round(time.time()-t))
if __name__=='__main__': (ROOT/'sculpt').mkdir(exist_ok=True); main(sys.argv[1:] or ['head','hand','body'])
