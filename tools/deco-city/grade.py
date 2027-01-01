import sys,math; pass
import bpy,numpy as np
from PIL import Image,ImageFilter,ImageDraw
mode,view,out=sys.argv[1:4]; TAG=sys.argv[5] if len(sys.argv)>5 else ''
def exr(f):
    i=bpy.data.images.load(f); i.colorspace_settings.name='Linear Rec.709' if 'Linear Rec.709' in [e.identifier for e in i.colorspace_settings.bl_rna.properties['name'].enum_items] else 'Non-Color'
    a=np.empty(i.size[0]*i.size[1]*4,np.float32); i.pixels.foreach_get(a); return a.reshape(i.size[1],i.size[0],4)[::-1]
a=exr(f'p{TAG}-{mode}-{view}.exr'); z=exr(f'q-{mode}-{view}.exr'); H,W=a.shape[:2]; rng=np.random.default_rng(4)
al=np.clip(a[...,3:],0,1); c=a[...,:3]; dist=np.where(z[...,3]>.01,z[...,0]/np.maximum(z[...,3],.01),9)*1000; hgt=z[...,1]*200
def blur(x,r): 
    from numpy.fft import rfft2,irfft2,rfftfreq,fftfreq
    h,w=x.shape[:2]; fy,fx=fftfreq(h)[:,None],rfftfreq(w)[None]; g=np.exp(-2*(math.pi*r)**2*(fx*fx+fy*fy)); return np.stack([irfft2(rfft2(x[...,k])*g,s=(h,w)) for k in range(x.shape[2])],-1)
def noise(oct,sx,sy):
    n=np.zeros((H,W)); amp=1
    for o in range(oct):
        k=2**o; q=rng.random((int(3*sy*k)+2,int(4*sx*k)+2)); n+=amp*np.asarray(Image.fromarray((q*255).astype('uint8')).resize((W,H),Image.BICUBIC))/255; amp*=.55
    return (n-n.min())/(n.max()-n.min())
yy=np.linspace(0,1,H)[:,None]; X=(np.arange(W)/W)[None]; br=noise(5,.35,5.0); pal=sys.argv[4] if len(sys.argv)>4 else 'rust'
cols={'rust':((.055,.030,.060),(.22,.075,.055),(.42,.085,.05)),'violet':((.045,.035,.09),(.13,.10,.22),(.30,.22,.40)),'night':((.045,.04,.075),(.10,.085,.16),(.15,.125,.22))}[pal]
top,mid,low=(np.array(q) for q in cols); hz={'kit':.95,'kitb':.9,'sky':.56,'street':.66,'front':.8}[view]; t=np.clip(yy/hz+.16*(br-.5),0,1)[...,None]
sky=np.where(t>.5,mid+(low-mid)*(t-.5)*2,top+(mid-top)*t*2)**2.2
far=np.clip((dist-420)/1500,0,1)[...,None]; near=c/np.maximum(al,.01)
# no mist: what is far only takes on the colour of the sky, and stays darker than it
img=near*(1-far*.86)+sky*.45*far*.86; img=np.where((dist[...,None]>6000),sky,img); img=img*al+sky*(1-al)
paint=noise(6,6,6)[...,None]; img*=.86+.28*paint
b=np.clip(img-.55,0,6); k=W/1600; img=img+.10*blur(b,3*k)+.05*blur(b,12*k)
img=np.clip(img*1.1,0,1.2); img=np.where(img>.8,.8+.2*np.tanh((img-.8)/.2),img); img=np.clip(img,0,1)**(1/2.2)
r=np.hypot((np.arange(W)/W-.5)[None],(np.arange(H)/H-.5)[:,None]); img*=(1-.55*np.clip(r-.35,0,1)**1.3)[...,None]; img+=(rng.random((H,W,1))-.5)*.028
Image.fromarray((np.clip(img,0,1)*255).astype('uint8')).save(out)
