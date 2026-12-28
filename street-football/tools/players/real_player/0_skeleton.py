# His real model (full detail) on the skeleton of the game's body: weights taken from the nearest skin with the same direction, then T-pose.
import bpy,sys,bmesh
import numpy as np
from scipy.spatial import cKDTree
detail,out,ratio=sys.argv[1],sys.argv[2],float(sys.argv[3]); G=sys.argv[4]; WD=sys.argv[5]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=G, guess_original_bind_pose=True)
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; gm=[o for o in bpy.data.objects if o.type=='MESH' and o.vertex_groups][0]
for o in list(bpy.data.objects):
    if o not in (arm,gm): bpy.data.objects.remove(o)
pose={b.name:b.matrix_basis.copy() for b in arm.pose.bones}
pairs={}
for s in ('Left','Right'):
    pairs[f'mixamorig_{s}UpLegHalf']=('mixamorig_Hips',f'mixamorig_{s}UpLeg'); pairs[f'mixamorig_{s}LegHalf']=(f'mixamorig_{s}UpLeg',f'mixamorig_{s}Leg'); pairs[f'mixamorig_{s}ForeArmHalf']=(f'mixamorig_{s}Arm',f'mixamorig_{s}ForeArm')
names=[b.name for b in arm.data.bones if b.name not in pairs]; ix={n:i for i,n in enumerate(names)}
gi={g.index:g.name for g in gm.vertex_groups}
def geo(o):
    M=np.array(o.matrix_world); n=len(o.data.vertices); a=np.empty(n*3); o.data.vertices.foreach_get('co',a); b=np.empty(n*3); o.data.vertices.foreach_get('normal',b)
    return a.reshape(-1,3)@M[:3,:3].T+M[:3,3], b.reshape(-1,3)@M[:3,:3].T
gp,gn=geo(gm); GW=np.zeros((len(gp),len(names)))
for v in gm.data.vertices:
    for g in v.groups:
        n=gi[g.group]
        for t,sh in (((pairs[n][0],.5),(pairs[n][1],.5)) if n in pairs else ((n,1),)): GW[v.index,ix[t]]+=g.weight*sh
GW/=GW.sum(1,keepdims=True)
# detailed model
before=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=detail); me=[o for o in bpy.data.objects if o not in before and o.type=='MESH'][0]
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=me; me.select_set(True); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bm=bmesh.new(); bm.from_mesh(me.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-6); bm.to_mesh(me.data); bm.free()
if me.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.seams_from_islands(mark_seams=True); bpy.ops.object.mode_set(mode='OBJECT')
if ratio<1:
    sv={v for e in me.data.edges if e.use_seam for v in e.vertices}; g=me.vertex_groups.new(name='keep'); g.add(list(sv),1.0,'REPLACE')
    m=me.modifiers.new('d','DECIMATE'); m.ratio=ratio; m.vertex_group='keep'; m.invert_vertex_group=True; m.vertex_group_factor=10; bpy.ops.object.modifier_apply(modifier='d')
for p in me.data.polygons: p.use_smooth=True
dp,dn=geo(me); off=(gp.min(0)+gp.max(0)-dp.min(0)-dp.max(0))/2
for _ in range(5):
    d0,j0=cKDTree(gp).query((dp+off)[::7]); off=off+np.median(gp[j0]-(dp+off)[::7],0)
from mathutils import Matrix
me.data.transform(Matrix.Translation(off.tolist())); me.data.update(); dp,dn=geo(me); print('moved',off.round(4)); print('detail',len(dp),len(me.data.polygons),dp.min(0).round(3),dp.max(0).round(3),'game',gp.min(0).round(3),gp.max(0).round(3))
k=.03; T=cKDTree(np.hstack([gp,gn*k])); d,j=T.query(np.hstack([dp,dn*k]),k=6); print('distance to the game skin: median %.4f 99%% %.4f max %.4f'%(np.median(d[:,0]),np.percentile(d[:,0],99),d[:,0].max()))
w=1/(d+1e-4)**2; w/=w.sum(1,keepdims=True); W=np.einsum('ij,ijk->ik',w,GW[j])
np.savez(WD+'/dbg.npz',dp=dp,dn=dn,W=W,names=np.array(names))
im=bpy.data.images['player_color.jpg']; S=im.size[0]; px=np.empty(S*S*4,'f'); im.pixels.foreach_get(px); px=px.reshape(S,S,4)
L=len(me.data.loops); lv=np.empty(L,int); me.data.loops.foreach_get('vertex_index',lv); uv=np.empty(L*2); me.data.uv_layers[0].data.foreach_get('uv',uv); uv=uv.reshape(-1,2)
C=np.zeros((len(dp),3)); cnt=np.zeros(len(dp)); np.add.at(C,lv,px[(uv[:,1]*S).astype(int).clip(0,S-1),(uv[:,0]*S).astype(int).clip(0,S-1),:3]); np.add.at(cnt,lv,1); C/=cnt[:,None]
E0=np.empty(len(me.data.edges)*2,int); me.data.edges.foreach_get('vertices',E0); np.savez(WD+'/dbg.npz',dp=dp,dn=dn,W=W,names=np.array(names),C=C,E=E0.reshape(-1,2)); None
# his left hand touches the shorts in the photograph's model: cut them apart
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
E0=E0.reshape(-1,2); low=dp[:,2]<1.1; T3=cKDTree(gp)
for s_ in ('Left','Right'):
    ai=[ix[f'mixamorig_{s_}{b}'] for b in ('Arm','ForeArm','Hand')]; ga=GW[:,ai].sum(1)>.5
    zone=low&(dp[:,0]*(1 if s_=='Left' else -1)>.12); a=W[:,ai].sum(1)>.5
    for _ in range(3):
        for want in (True,False):
            m_=zone&(a==want); k_=m_[E0[:,0]]&m_[E0[:,1]]; e=E0[k_]; nc,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(dp),)*2),directed=False)
            size=np.bincount(lab[m_],minlength=nc); touch=np.zeros(nc,bool); cr=E0[a[E0[:,0]]!=a[E0[:,1]]]; touch[lab[cr.ravel()]]=True
            bad=m_&(size[lab]<400)&touch[lab]; a[bad]=not want
    was=W[:,ai].sum(1)>.5; ch=np.nonzero(zone&(was!=a))[0]
    for want in (True,False):
        c_=np.nonzero(zone&(a==want))[0]; g_=np.nonzero(ga==want)[0]
        dq,q_=cKDTree(np.hstack([gp[g_],gn[g_]*k])).query(np.hstack([dp[c_],dn[c_]*k]),k=6); wq=1/(dq+1e-4)**2; wq/=wq.sum(1,keepdims=True); W[c_]=np.einsum('ij,ijk->ik',wq,GW[g_[q_]])
    ARM=globals().setdefault('ARM',{}); ARM[s_]=(zone,a); print(s_,'points moved to the right side',len(ch))
bm=bmesh.new(); bm.from_mesh(me.data); bm.verts.ensure_lookup_table(); uvl=bm.loops.layers.uv.active; idl=bm.verts.layers.int.new('pid'); cut=set()
for v in bm.verts: v[idl]=v.index
uvl=bm.loops.layers.uv.active
for zone,a in ARM.values():
    for f in bm.faces:
        v=[x.index for x in f.verts]
        if all(zone[i] for i in v) and len({bool(a[i]) for i in v})>1: cut.add(f)
rim={v for f in cut for v in f.verts}; old_uv={v:next((l[uvl].uv.copy() for l in v.link_loops if l.face not in cut),None) for v in rim}
bmesh.ops.delete(bm,geom=list(cut),context='FACES'); 
bm.verts.index_update()
bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary and e.verts[0] in rim and e.verts[1] in rim],sides=0)
new=[f for f in bm.faces if len(f.verts)>3 or (all(v in rim for v in f.verts) and f.material_index==0 and f.calc_area()>0 and any(l[uvl].uv.length==0 for l in f.loops))]
r_=bmesh.ops.triangulate(bm,faces=new)
for f in r_['faces']+[f for f in new if f.is_valid]:
    f.smooth=True
    for l in f.loops:
        if old_uv.get(l.vert) is not None: l[uvl].uv=old_uv[l.vert]
left=[e for e in bm.edges if e.is_boundary and e.verts[0] in rim and e.verts[1] in rim]
try:
    q=bmesh.ops.triangle_fill(bm,edges=left,use_beauty=True) if left else {'geom':[]}
    extra=[x for x in q['geom'] if isinstance(x,bmesh.types.BMFace)]
except Exception as ex: extra=[]; print('fill',ex)
# where the hand was, the shorts get their own black
za,aa=ARM['Left']; bm.verts.index_update(); ids={v:v[idl] for v in bm.verts}
cz=[i for v in rim if v.is_valid for i in [ids[v]] if za[i] and not aa[i]]; rp=dp[cz]
if len(cz):
    near=cKDTree(rp).query(dp)[0]<.03; body=za&~aa&near; skin=(C[:,0]-C[:,2]>.045)
    dark=np.nonzero(za&~aa&(C.max(1)<.13)&~near)[0]; dv=dark[cKDTree(dp[dark]).query(rp.mean(0))[1]]
    dvert=next(v for v in bm.verts if ids[v]==dv); duv=dvert.link_loops[0][uvl].uv.copy(); done=0
    fresh=set(r_['faces'])|set(extra)
    for f in bm.faces:
        i=[ids[v] for v in f.verts]
        if all(body[x] for x in i) and (f in fresh or any(skin[x] or C[x].max()>.16 for x in i)):
            done+=1
            for l in f.loops: l[uvl].uv=duv
    print('painted',done,'extra',len(extra))
print('cut faces',len(cut),'closed with',len(r_['faces']),'open edges',sum(e.is_boundary for e in bm.edges),'points',len(bm.verts),len(dp))
keep=np.array([v[idl] for v in bm.verts]); W=W[keep]; dp=dp[keep]; bm.verts.layers.int.remove(idl)
bm.to_mesh(me.data); bm.free()
# soften a little along the surface
E=np.empty(len(me.data.edges)*2,int); me.data.edges.foreach_get('vertices',E); E=E.reshape(-1,2)
from scipy.sparse import coo_matrix
A=coo_matrix((np.ones(len(E)*2),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),shape=(len(dp),)*2).tocsr(); deg=np.maximum(1,np.asarray(A.sum(1)).ravel())
for _ in range(6): W=.5*W+.5*(A@W)/deg[:,None]
o=np.argsort(-W,1)[:,:4]; M=np.zeros_like(W); np.put_along_axis(M,o,np.take_along_axis(W,o,1),1); M[M<.01]=0; M/=M.sum(1,keepdims=True)
me.vertex_groups.clear()
for n in names:
    g=me.vertex_groups.new(name=n); c=M[:,ix[n]]; q=np.round(c,3)
    for val in np.unique(q[q>0]): g.add(np.nonzero(q==val)[0].tolist(),float(val),'REPLACE')
bpy.data.objects.remove(gm)
mod=me.modifiers.new('Armature','ARMATURE'); mod.object=arm
for b in arm.pose.bones: b.matrix_basis=pose[b.name]
bpy.context.view_layer.update()
# T-pose becomes the rest pose
bpy.context.view_layer.objects.active=me; bpy.ops.object.modifier_apply(modifier='Armature')
bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True); bpy.context.view_layer.objects.active=arm
bpy.ops.object.mode_set(mode='POSE'); bpy.ops.pose.armature_apply(); bpy.ops.object.mode_set(mode='EDIT')
for n in pairs: arm.data.edit_bones.remove(arm.data.edit_bones[n])
bpy.ops.object.mode_set(mode='OBJECT')
for b in arm.data.bones: b.name=b.name.replace('mixamorig_','mixamorig:')
for g in me.vertex_groups: g.name=g.name.replace('mixamorig_','mixamorig:')
mod=me.modifiers.new('Armature','ARMATURE'); mod.object=arm; me.parent=arm
arm.name='Armature'; me.name=me.data.name='Player'
# color and relief only
nt=me.data.materials[0].node_tree; p=[x for x in nt.nodes if x.type=='BSDF_PRINCIPLED'][0]
for s,v in (('Metallic',0),('Roughness',.75)):
    for l in list(p.inputs[s].links): nt.links.remove(l)
    p.inputs[s].default_value=v
if arm.animation_data: arm.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True); me.select_set(True); bpy.context.view_layer.objects.active=arm
bpy.ops.export_scene.fbx(filepath=out,use_selection=True,object_types={'ARMATURE','MESH'},path_mode='COPY',embed_textures=True,add_leaf_bones=False,bake_anim=False,mesh_smooth_type='OFF',apply_scale_options='FBX_SCALE_ALL',use_armature_deform_only=False)
