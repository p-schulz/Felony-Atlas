import bpy,math,sys; from mathutils import Vector
import os; S=os.environ['DECO']+'/'; W,H,N=(int(x) for x in sys.argv[1:4]); bpy.ops.wm.open_mainfile(filepath=S+'cars.blend'); sc=bpy.context.scene
yaw=math.radians(33)
for i,n in enumerate(('saloon','coupe','police','cab','sedan2','van')):
    for o in bpy.data.collections['car_'+n].objects:
        o.location=((i%3)*6.1-6.1,-(i//3)*5.0,0) ; 
    r=bpy.data.objects.new('r'+n,None); sc.collection.objects.link(r); r.rotation_euler=(0,0,-yaw); r.location=((i%3)*6.1-6.1,-(i//3)*5.2,0)
    for o in list(bpy.data.collections['car_'+n].objects):
        if o.name.startswith('sq'): bpy.data.objects.remove(o)
    for o in bpy.data.collections['car_'+n].objects: o.location=(0,0,0); o.parent=r
m=bpy.data.materials.new('fl'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.03,.028,.03,1); b.inputs['Roughness'].default_value=.22
me=bpy.data.meshes.new('f'); me.from_pydata([(-60,-60,0),(60,-60,0),(60,60,0),(-60,60,0)],[],[(0,1,2,3)]); me.materials.append(m); sc.collection.objects.link(bpy.data.objects.new('f',me))
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.10,.035,.028,1); w.node_tree.nodes['Background'].inputs[1].default_value=.6
def area(p,to,e,c,sx,sy):
    l=bpy.data.lights.new('a','AREA'); l.energy=e; l.color=c; l.shape='RECTANGLE'; l.size=sx; l.size_y=sy; o=bpy.data.objects.new('a',l); o.location=p; o.rotation_euler=(Vector(to)-Vector(p)).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(o)
area((0,-3,11),(0,-2,0),900,(1,.72,.5),16,2.2); area((-14,10,5),(0,-2,.8),900,(1,.2,.1),10,3); area((14,-9,6),(0,-2,.8),420,(.75,.82,1),4,4)
c=bpy.data.cameras.new('c'); c.angle=math.radians(44); o=bpy.data.objects.new('c',c); o.location=(0.9,-25,8.6); o.rotation_euler=(Vector((0,-2.7,.55))-o.location).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(o); sc.camera=o
sc.render.engine='CYCLES'; sc.cycles.samples=N; sc.cycles.use_denoising=True; sc.render.resolution_x=W; sc.render.resolution_y=H; sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - High Contrast'; sc.view_settings.exposure=1.2; sc.render.filepath=S+'cars.png'; bpy.ops.render.render(write_still=True)
