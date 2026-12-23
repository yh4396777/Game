"""Sculpt and UV the original keeper head, then comb a swept-back 3-D haircut.
Used in Blender by keeper_cut. The facial landmarks refer only to lei_front.png.
"""
import math
from random import Random

import bpy
import numpy as np
from mathutils import Vector


def smooth(a, b, t):
    u = np.clip((t-a)/(b-a), 0., 1.)
    return u*u*(3.-2.*u)


def front_weight(a, x, y):
    return smooth(-15.,-24.,x)*np.exp(-((a-7.2)/4)**2-((y-15.)/3.6)**2)


def refine_profile(pts, skin, edges):
    """Fair the cheek in 3-D. Leave the eyelid margins and the separate globes alone."""
    x, y, z = pts.T.copy()
    a = abs(z)
    def field(cx, w, cy, h):
        return np.exp(-((a-cx)/w)**2-((y-cy)/h)**2)
    front = smooth(-12., -24., x)*skin
    side = smooth(1., -19., x)*skin
    # Shorten the bridge before turning under the tip. The alae project
    # separately above the philtrum, keeping the nostrils behind the septum.
    bridge = field(0., 4.1, 26.2, 5.2)
    tip = field(0., 3.8, 23.2, 2.65)
    ala = field(4.36, 1.66, 23.95, 1.87)
    nostril = field(3.25, 1.07, 22.36, .74)
    pts[:,0] += front*(1.48*bridge+.48*tip+.64*ala+.35*nostril
                       -.61*field(5.45, 1.9, 23.73, 2.18))
    pts[:,1] += front*(.65*tip+.24*ala-.31*field(0., 3., 37., 2.65))
    # Ease the transition from zygoma to cheek pad and from mouth corners
    # to the masseter. Narrow the mandibular angle towards a rounded chin.
    pts[:,0] -= side*(1.16*field(14., 5.4, 21.6, 7.)+.75*field(8.5, 5., 22., 4.8))
    pts[:,2] += np.sign(z)*side*(.73*field(16., 5., 22., 6.)-1.03*field(16., 7., 10., 6.6)
                                 +.25*field(11., 6.5, 5., 5.5))
    pts[:,1] += side*smooth(5., 19., a)*smooth(17., 6., y)*smooth(-2., 4., y)*1.46
    # The lips wrap round the dental arch. Keep a single narrow contact
    # line and a labiomental fold rather than a vertical slab below the nose.
    lip = 15.18-.016*a*a+.14*np.tanh(z/3.)
    mouth = front*np.exp(-(a/8.)**4)
    pts[:,0] += mouth*(.22*np.exp(-((y-lip)/.4)**2)
                       -.55*np.exp(-((y-lip-.95)/.82)**2)
                       -.88*np.exp(-((y-lip+1.29)/1.15)**2))
    pts[:,0] += front*(.36*field(0., 7., 10.85, 1.32)-.7*field(0., 6., 7., 2.65))
    # Shape the lower orbital rim and tear trough, taper the glabella
    # into the forehead, and carry the chin around to the mandibular body.
    pts[:,0] -= front*(.46*field(9.5, 5.4, 31.3, 1.4)-.21*field(9., 4.3, 30., .82)
                       -.42*field(3., 7., 41., 3.7)+.38*field(6.7, 5.8, 7., 3.2))
    pts[:,2] += side*np.sign(z)*.54*field(14., 6.1, 13.5, 6.2)
    # Fair only the uneven large planes. No welding across eyelids, lips
    # or the cartilage of the nose. Relaxation is performed before normals.
    zone = side*smooth(2., 8., y)*smooth(35., 30., y)*smooth(5., 10., a)
    zone = np.maximum(zone, .62*front*field(0., 6., 25., 5.4))
    rows, cols = np.concatenate((edges, edges[:, ::-1])).T
    count = np.maximum(1., np.bincount(rows, minlength=len(pts)))
    for _ in range(8):
        avg = np.stack([np.bincount(rows, weights=v[cols], minlength=len(pts))/count
                        for v in pts.T], axis=1)
        pts += (avg-pts)*(.54*zone[:,None])
    # Round the turn under the beard, then carry the jaw up behind the
    # masseter. Leave the crease below the lip and the tip of the chin.
    jaw = side*smooth(1., 7., y)*smooth(19., 9., y)
    pts[:,1] += jaw*(.85*field(13., 7., 8., 5.)-.34*field(0., 6., 5., 3.))
    pts[:,0] -= jaw*(.69*field(4., 7., 6., 4.)+.36*field(11., 6., 10., 4.))
    pts[:,2] += jaw*np.sign(z)*.54*field(16., 4., 12., 5.)
    # A curved nasolabial fold and a separate corner plane turn the lip
    # towards the cheek. Keep the centre line out of the blink weight.
    fold = field(5.6+.37*(23.-y), 1.15, 20., 5.25)
    pts[:,0] += front*(.48*fold+.38*field(7.3,1.42,15.5,1.9)
                      -.58*field(11.,3.5,21.3,5.6)-.51*field(12.,4.8,28.,3.4))
    pts[:,2] += side*np.sign(z)*(.74*field(15.,4.5,27.,4.2)-.51*field(17.,4.,20.,4.))
    # Cut back below the mandibular angle so the neck begins behind the
    # beard, with a shallow groove from under the ear towards the collar.
    hollow = smooth(-23.,-11.,x)*smooth(3.,-6.,x)*skin
    pts[:,2] -= np.sign(z)*hollow*1.12*field(15.,5.,8.+.43*(x+13.),3.9)


def sculpt(read, record, index, tris):
    xyz, _, uv, _ = read(index)
    # Eliminate the old cap and fringe. Retain the eyelids, eyeballs, jaw and neck.
    keep = uv[:, 0] < 6
    remap = np.cumsum(keep)-1
    faces = remap[tris[keep[tris].all(axis=1)]].copy()
    v = xyz[keep].copy()
    tags = uv[keep]
    x, y, z = v.T.copy()
    a = abs(z)
    mask = (tags[:, 0] == 4).astype(float)
    front = smooth(-10., -24., x)*mask
    def lobe(level, spread, y0, h):
        return np.exp(-((a-level)/spread)**2-((y-y0)/h)**2)
    # Rugged orbital ridge, fatigued hollow under the cheekbone, broad chin and a
    # slight asymmetry at the lip. Preserve the lash line for the in-game blink.
    brow = lobe(8.6, 9., 39.3+.13*a, 2.8)
    cheek = lobe(13., 6.9, 26.+.26*a, 3.4)
    hollows = lobe(16., 5.3, 20.5, 4.7)
    beard = smooth(15.+.48*a, 9.+.48*a, y)*smooth(-2.,5.,y)*smooth(4.,-15.,x)*mask
    v[:, 0] -= front*(.81*brow+.48*cheek-.15*hollows+.78*lobe(1.,5.,28.,5.5)
                      +.54*lobe(4.,1.5,23.,1.7)+.89*lobe(4.,5.,18.3,1.8))
    v[:, 0] -= beard*(1.97+.11*np.cos(.73*z))
    v[:, 1] += front*(.78+.43*np.tanh(z*.31))*lobe(7.3,4.1,15.,3.3)
    v[:, 1] -= beard*2.65
    v[:, 2] *= 1.+mask*(.067*lobe(15.,9.,11.,7.)+.022*lobe(14.,7.,29.,6.))+.047*beard
    # Recess the inherited pinna under the new swept shell. Keep the cheek
    # and temporal arch continuous around the attachment.
    socket = smooth(18., 23., y)*smooth(42., 38., y)*smooth(-9., -5., x)*smooth(9., 5., x)
    v[:, 2] -= np.sign(z)*socket*np.maximum(0.,a-17.8)
    # The original neck was just three extruded rings. Even their radii
    # before subdivision, then place the two sternomastoid insertions.
    axis = x-4.6
    scale = np.maximum(np.hypot(axis,z), 1.)
    blend = smooth(10.,-4.,y)*smooth(7.,14.,scale)
    base_w = 16.0+4.5*smooth(-6.,-27.,y)
    v[:, 2] += blend*(base_w*z/scale-v[:, 2])
    v[:, 0] += blend*(4.6+(base_w+.65)*axis/scale-v[:, 0])
    # Use a Catmull-Clark limit surface in Blender. Lock shading and texture
    # landmarks to the rest pose and interpolate those with the geometry.
    mesh = bpy.data.meshes.new("Lei")
    mesh.from_pydata(v.tolist(), [], faces[:, ::-1].tolist())
    mesh.update()
    attr = mesh.attributes.new("source", "FLOAT_VECTOR", "POINT")
    attr.data.foreach_set("vector", np.ascontiguousarray(xyz[keep]).ravel())
    attr = mesh.attributes.new("slot", "FLOAT_VECTOR", "POINT")
    attr.data.foreach_set("vector", np.c_[tags, np.zeros(len(tags), np.float32)].ravel())
    obj = bpy.data.objects.new("Lei", mesh)
    bpy.context.collection.objects.link(obj)
    obj.modifiers.new("Planes", 'SUBSURF').levels = 1
    geo = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    pts = np.array([p.co[:] for p in geo.vertices])
    # Refine the neck *after* interpolation, tapering into the collar and
    # behind the earlobe. Give the throat a larynx and two shallow fossae.
    xx,yy,zz = pts.T.copy()
    axis = xx-4.6
    length = np.maximum(1.,np.hypot(axis,zz))
    azimuth = np.arctan2(abs(zz),-axis)
    angle = .88+.023*(yy+7.)
    muscle = np.exp(-((azimuth-angle)/.195)**2)
    hollow = np.exp(-((azimuth-angle-.25)/.27)**2)
    larynx = np.exp(-(azimuth/.23)**2-((yy+6.)/4.)**2)
    nape = smooth(1.85,2.65,azimuth)
    depth = (1.8*muscle-.62*hollow+1.53*larynx+1.3*nape)*smooth(22.,8.,yy)*smooth(-27.,-15.,yy)
    depth *= smooth(9.,14.,length)*smooth(-20.,-12.,xx)
    pts[:,0] += depth*axis/length
    pts[:,2] += depth*zz/length
    edge_ids = np.empty(2*len(geo.edges), np.int32)
    geo.edges.foreach_get("vertices", edge_ids)
    skin = np.array([round(p.vector[0]) == 4 for p in geo.attributes["slot"].data])
    refine_profile(pts, skin, edge_ids.reshape(-1,2))
    # Keep checks in model units, before the head joint and camera transform.
    axis_tip = skin & (abs(pts[:,2]) < 1.) & (pts[:,1] > 22.) & (pts[:,1] < 28.)
    axis_lip = skin & (abs(pts[:,2]) < 1.) & (pts[:,1] > 15.) & (pts[:,1] < 18.)
    projection = pts[axis_lip,0].min()-pts[axis_tip,0].min()
    if not 2.3 < projection < 4.55:
        raise ValueError(f"Lei | nose-to-lip projection changed: {projection:.2f}")
    print(f"Lei | tip to upper lip: {projection:.2f}")
    geo.vertices.foreach_set("co", np.ascontiguousarray(pts,np.float32).ravel())
    geo.update()
    n = np.array([p.normal[:] for p in geo.vertices])
    src = np.array([p.vector[:] for p in geo.attributes["source"].data])
    slots = np.array([p.vector[:2] for p in geo.attributes["slot"].data])
    slots[:, 0] = slots[:, 0].round()
    x,y,z = src.T
    # Bend the chart around cheekbones into the ears, without duplicating the
    # eye on the temple. After the jaw, the underside turns into the neck.
    a = abs(z)
    width = np.interp(a,[0,4,8.28,12,16,20,24],[0,.059,.1195,.17,.218,.257,.324])
    width += smooth(-24.,3.,x)*.052*smooth(4.,16.,a)
    u = .5+np.sign(z)*width
    t = np.interp(y,[-22,0,3.5,7,11,15.1,18,22,26,31,35.8,39.4,47,54,67],
                  [.994,.91,.87,.811,.737,.665,.624,.581,.54,.47,.403,.362,.249,.162,.04])
    # Stop the beard at the mandibular angle. Keep the neck sample inside
    # bare neck, never carry the black hair at the edge of the reference down.
    t += .007*front_weight(a, x, y)
    # The original sketch has a shadow below the nose. Confine its
    # darkest band to the alae and put the vermilion on the lip roll.
    t -= .011*smooth(-21.,-28.,x)*np.exp(-(a/5.8)**4-((y-22.8)/1.84)**2)
    t += .005*smooth(-21.,-28.,x)*np.exp(-(a/8.)**4-((y-14.6)/1.85)**2)
    neck = np.maximum(smooth(-18.,-4.,x)*smooth(20.,5.,y), smooth(1.,-8.,y))
    u += neck*(.5+.186*np.sign(z)-u)
    t += neck*(.978-t)
    # Ears and sideburns on the outside of the cranium, away from the eye.
    # Unwrap around the *final* temple, using depth as the horizontal axis
    # once the cheek turns away from camera. Keep the painted ears outside
    # the chart, without stretching a single column across the sideburns.
    px,py,pz = pts.T
    side = smooth(-26.,-20.,px)*smooth(12.,16.,abs(pz))*smooth(9.,21.,py)
    hairline = np.interp(px,[-26,-21,-14,-5,4],[.204,.227,.246,.267,.269])
    u += side*(.5+np.sign(z)*hairline-u)
    slope = .0033*(px+17.)*smooth(15.,25.,py)*smooth(45.,36.,py)
    t += side*(np.interp(py,[12,19,26,35,42,54],[.73,.61,.54,.415,.328,.21])+slope-t)
    # Store the two corneal axes relative to their own globe. The radius
    # and catchlight are resolved per fragment, including during a blink.
    for sign in (-1.,1.):
        eye = (slots[:,0] == 5) & (sign*pz>0.)
        for axis,uv in [(pz,u),(py,t)]:
            lo,hi = axis[eye].min(),axis[eye].max()
            uv[eye] = .05+.9*(axis[eye]-lo)/(hi-lo)
    if n[(x < -29) & (y>23) & (y<29),0].mean()>0: n *= -1
    geo.calc_loop_triangles()
    tone = np.ones((len(n),4))
    # Soft transition to unprojected throat and mastoid skin, especially
    # behind the mandibular angle. Exclude hair and glasses from the neck.
    tone[:,3] = smooth(-4.,6.,y)*smooth(8.,-7.,x)*smooth(-.12,.84,1.-neck)
    tone[:,3] *= 1.-smooth(-13.,-5.,x)*smooth(12.,18.,a)*smooth(9.,20.,y)*smooth(45.,34.,y)
    tone[:,3] *= 1.-smooth(-17.,-7.,x)*smooth(21.,10.,y)
    record("Skull", pts, n, slots, tone, np.column_stack((u,t)),
           [tri.vertices[:] for tri in geo.loop_triangles])
    return pts[skin]


def ears(record):
    # Connected polar patches with a rolled return on the skull side.
    # The conchal bowl is excavated from the surface, not painted on.
    vertices, colors, faces = [], [], []
    na, nr = 104, 46
    for sign in (1.,-1.):
        center = len(vertices)
        vertices.append((-.6,30.,sign*19.2))
        colors.append((.24,.10,.065,0.))
        for k in range(1,nr+1):
            r = k/nr
            for j in range(na):
                angle = j*math.tau/na
                s,c = math.sin(angle),math.cos(angle)
                h = 30.+r*(9.15 if s>0 else 10.15)*s
                x = -.6+.218*(h-30.)+r*c*(5.1+.8*s)
                def bump(cx,cy,w,d):
                    return math.exp(-((x-cx)/w)**2-((h-cy)/d)**2)
                # Helix, scapha and two crura of the antihelix.
                helix = math.exp(-((r-.822)/.123)**2)*smoothstep(-.91,-.26,s)
                anti = math.exp(-((x-(1.66+.13*(h-30.)))/.93)**2-((h-30.)/4.7)**2)
                fork = math.exp(-((h-33.1+.25*x)/1.1)**2-((x-.45)/2.8)**2)
                tragus = bump(-3.66,28.2,1.08,1.33)
                lip = bump(-1.82,25.3,1.48,1.1)
                cav = bump(-1.22,28.75,2.27,2.37)
                lobe = bump(-2.71,23.15,2.7,2.6)
                inner = 1.76*anti+1.55*fork+1.98*tragus+lip-2.46*cav+1.34*lobe
                # Slope into the temple at the tragus. The back rim stands
                # away from the skull, the lobe rolls smoothly underneath.
                height = 20.76+.29*x+1.74*helix+1.04*inner
                height += .66*bump(-2.65,29.4,1.22,1.74)-.55*bump(.25,32.1,1.32,1.01)
                # Widen the attachment only in front. Blend the tragus and
                # lobule into the temporal plane, leaving the helix free.
                root = smoothstep(.05,-.8,c)*smoothstep(.95,.32,s)
                x -= 2.65*root*smoothstep(.52,1.,r)
                start = .79+.08*c+.04*s-.13*root
                height += (16.4+1.4*root-height)*smoothstep(start,1.,r)
                height = 19.2+(height-19.2)*smoothstep(0.,.19,r)
                vertices.append((x,h,sign*height))
                shade = .81+.13*helix+.07*inner-.17*cav+.06*root
                colors.append((.52*shade,.30*shade,.212*shade,0.))
                a = center+1+(k-1)*na+j
                b = center+1+(k-1)*na+(j+1)%na
                if k==1: faces.append((center,a,b))
                else: faces.extend([(a-na,a,b),(a-na,b,b-na)])
        if sign<0:
            faces = [t[::-1] if t[0]>=center else t for t in faces]
    mesh = bpy.data.meshes.new("Auricle")
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    record("Auricle",vertices,[p.normal[:] for p in mesh.vertices],[(-1,0)]*len(vertices),
           colors,[(8.,.5)]*len(vertices),faces)


def smoothstep(a,b,t):
    f=max(0.,min(1.,(t-a)/(b-a)))
    return f*f*(3.-2.*f)


def hair(detail, read, index, skin):
    # Broad volume, combed lock, then flyaways. All of them are in head space.
    rng = Random(2145)
    h = detail()
    v, _, ids, _ = read(index)
    scalp = v[(ids[:,0]==4) & (v[:,1] > 14) & (abs(v[:,2]) < 21)]
    center = np.array([-1.,39.,0.])
    rad = np.linalg.norm(scalp-center, axis=1)
    dirs = (scalp-center)/rad[:,None]
    # Surface indexed by forehead-to-nape and ear-to-ear angle.
    a = np.linspace(-math.pi, math.pi, 112, endpoint=False)
    c,s = np.cos(a),np.sin(a)
    end = 1.76-.77*c+.082*np.cos(4*a)-.064*np.cos(2*a)+.041*np.sin(3*a)+.037*np.sin(11*a+.5)
    end += .2*np.maximum(0, -c)
    f = np.linspace(0.,1.,26)[:,None]
    p = .001+end*f
    rays = np.stack([-np.sin(p)*c,np.cos(p),np.sin(p)*s],axis=2)
    k = np.argpartition(rays.reshape(-1,3) @ dirs.T,-5,axis=1)[:,-5:]
    radius = rad[k].mean(1).reshape(p.shape)
    for _ in range(4):
        radius = .5*radius+.25*np.roll(radius,1,1)+.25*np.roll(radius,-1,1)
    radius += (4.3-3.6*f+.54*np.sin(13*a-3*f)+.20*np.sin(26*a-5*f))
    radius[-2] -= 1.15
    radius[-1] -= 2.9
    points = center+rays*radius[...,None]
    points[:,:,1] -= 3*f*np.maximum(0.,-c)
    points[:,:,0] += 2.2*f*np.maximum(0.,-c)
    # Expose the upper helix. Roll the sideburn around it and tuck locks
    # behind the pinna. Apply the same constraint to scalp and guide curves.
    def over_ear(p):
        lateral = smoothstep(12.,18.,abs(p[2]))
        arc = 40.35-.087*(p[0]+.6)**2
        lift = max(0.,arc-p[1])*lateral*smoothstep(22.,33.,p[1])
        p[1] += lift
        return p
    for strip in points:
        for p in strip: over_ear(p)
    size = len(a)
    for i, line in enumerate(points):
        for j, pt in enumerate(line):
            dark=.055+.041*math.cos(29*a[j]-float(f[i,0])*8.)**2
            h.v.append(pt)
            h.col.append((dark,dark*.92,dark*.89,0.))
            h.kind.append([6,.35])
            if i:
                u,v=i*size+j,i*size+(j+1)%size
                h.indices.extend(((u-size,u,v),(u-size,v,v-size)))
    # Distribute tapered locks over the scalp. Follow the swept part on the
    # crown and curl down behind the ear. Individual strands never point radially.
    def sample(angle, frac):
        q = (angle+math.pi)*size/math.tau
        j = int(math.floor(q))%size
        i = min(24, max(0, int(25*frac)))
        def layer(row):
            a = points[row,j]
            return a+(q-math.floor(q))*(points[row,(j+1)%size]-a)
        return Vector(layer(i)+(frac*25-i)*(layer(i+1)-layer(i)))

    # From the off-centre part across the temples, then down behind the ear.
    # Both ends taper under the adjacent locks instead of ending above the shell.
    for j in range(545):
        lead = j<146
        sign = -1 if j%2 else 1
        a0 = .135+sign*(rng.uniform(-.09,1.67) if lead else rng.uniform(-.10,2.95))
        start = rng.uniform(.91, .995) if lead else rng.uniform(.05,.91)
        across = min(1.,max(.0,1.-abs(a0)/2.2))
        sweep = rng.uniform(.52,1.28)
        curl = rng.uniform(.1,.29)
        wave = rng.uniform(-.049,.049)
        altitude = rng.uniform(1.0,3.9) if lead else rng.uniform(.4,2.1)
        if j%8==0: altitude *= 1.37
        r = rng.uniform(.17,.67) if lead else rng.uniform(.14,.59)
        tint = .041+rng.random()**3*.137
        if 1.15<abs(a0)<1.84 and start>.72: tint*=1.75
        path, diam = [], []
        for t in np.linspace(0.,1.,9):
            u = a0+sign*(t*sweep*(.48+across*.52)+wave*math.sin(math.tau*t))
            f1 = start-t*curl*across+wave*math.sin(5*t)+(1.-across)*t*.16
            p = sample(u, min(.954, max(.025,f1)))
            rise = altitude*math.sin(math.pi*t)**.85-.45*max(0,1.-t*6)
            p += (p-Vector(center)).normalized()*rise
            if f1>.95 and abs(a0)>1.74: p.y-=min(4.,(f1-.95)*32.)
            path.append(over_ear(p))
            diam.append(float(r*(.21+.9*math.sin(math.pi*t)**.59)*(1.-t**7*.91)))
        h.cord(path,diam,(tint,tint*.95,tint*.98),6,5)
    for side in [-1,1]:
        for j in range(12):
            x = rng.uniform(-.73,.91)
            z = rng.uniform(-1.6,1.6)
            turns = [(-20.,58.,8.),(-23.,59.,10.),(-25.5,58.6,11.),(-27.6,57.,11.6),
                     (-28.,55.,12.8),(-28.,52.,13.),(-27.3,49.,13.),(-27.6,47.,12.6),(-27.,45.,12.)]
            end = rng.uniform(.57,1.02)
            path = [Vector((p[0]+x, 58+(p[1]-58)*end, side*(p[2]+z))) for p in turns]
            h.cord(path, [.22,.27,.25,.23,.21,.16,.13,.07,.014], (.038,.031,.027),6,5)
    # Root fine sideburns in the finished cheek, bridging the hair cap
    # and beard. Fit each strand to its own side of the asymmetric jaw.
    x,y,z = skin.T
    for sign in (-1.,1.):
        patch = skin[(x>-21)&(x<-4)&(y>10)&(y<49)&(sign*z>13)]
        for j in range(192):
            crown = rng.uniform(17.,45.)
            root = rng.uniform(-15.5,-8.)-.29*max(0.,28.-crown)
            length = rng.uniform(2.,6.)
            curl = rng.uniform(-.65,1.1)
            path = []
            for t in np.linspace(0.,1.,6):
                px = root+curl*math.sin(t*3.)+t*np.clip((crown-30.)*.22,-2.,2.)
                py = crown-length*t
                weights = np.exp(-((patch[:,0]-px)**2+(patch[:,1]-py)**2)/1.65)
                depth = np.average(patch[:,2],weights=weights)
                path.append((px,py,depth+sign*(.45*math.sin(t*2.65)-.12)))
            tone = .22+.14*rng.random()**2
            h.cord(path,[.105,.177,.152,.119,.075,.01],(tone,tone*.86,tone*.77),6,5)
    h.save("Salt")
