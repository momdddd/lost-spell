"""Build the three modular GLBs. Units are metres, Y up, +Z toward the viewer.
A section travels along its centreline, starting at the front (+Z) and
running toward +X. Hat UV.x stores the influence of the spring at the tip.
"""
import json, struct
from pathlib import Path
from math import pi, sin, cos, tau
import numpy as np

out = Path(__file__).resolve().parents[1] / "game/actors/models"
out.mkdir(exist_ok=True)
V = lambda *a: np.array(a,dtype=float)
def unit(v):
    return v / max(1e-9,np.linalg.norm(v))
def tint(c,k=1):
    if isinstance(c,str):
        c = ((np.array(list(bytes.fromhex(c)))/255+.055)/1.055)**2.4
    return np.clip(c*k,0,1)

def part(name,origin=(0,0,0)):
    global obj, weight
    weight = 0
    obj = parts[name] = [np.array(origin),[],[],[],[]]

def surface(points,faces,colors,smooth=.62,weights=None):
    p = np.asarray(points)
    tri = np.asarray(faces)
    a,b,c = p[tri].transpose(1,0,2)
    norms = np.cross(b-a,c-a)
    norms /= np.maximum(1e-10,np.linalg.norm(norms,axis=1)[:,None])
    av = np.zeros_like(p,dtype=float)
    for col in tri.T: np.add.at(av,col,norms)
    av /= np.maximum(1e-10,np.linalg.norm(av,axis=1)[:,None])
    ns = smooth*av[tri]+(1-smooth)*norms[:,None,:]
    ns /= np.maximum(1e-10,np.linalg.norm(ns,axis=2)[:,:,None])
    x = tri.flatten()
    obj[1].extend(p[x]-obj[0])
    obj[2].extend(ns.reshape(-1,3))
    obj[3].extend(np.asarray(colors)[x])
    w = np.asarray(weights)[x] if weights is not None else np.full(len(x),weight)
    obj[4].extend(np.stack((w,np.zeros_like(w)),axis=1))

def loft(rows,colors,s=.62,weights=None,cap=True):
    n=len(rows[0])
    pts=[v for r in rows for v in r]
    cs=[tint(c) for c in colors for _ in range(n)]
    ws=[w for w in weights for _ in range(n)] if weights else None
    f=[]
    for j in range(len(rows)-1):
        for i in range(n):
            a,b=j*n+i,j*n+(i+1)%n
            if (i+j)%2: f.extend([(a,b,a+n),(b,b+n,a+n)])
            else: f.extend([(a,b,b+n),(a,b+n,a+n)])
    if cap:
        k = len(pts)-n
        f += [(0,i+1,i) for i in range(1,n-1)]
        f += [(k,k+i,k+i+1) for i in range(1,n-1)]
    surface(pts,f,cs,s,ws)

def ring(y,rx,rz,x=0,z=0,n=16,warp=lambda a:0,spin=0):
    return [V(x+rx*sin(a),y+warp(a),z+rz*cos(a)) for a in (spin+tau*i/n for i in range(n))]

def tube(path,radii,c,n=9,s=.76):
    path=np.array(path,dtype=float)
    rows=[]
    u=None
    for i,p in enumerate(path):
        axis=unit(path[min(i+1,len(path)-1)]-path[max(0,i-1)])
        if u is None: u=V(0,0,1) if abs(axis[2])<.88 else V(1,0,0)
        v=unit(np.cross(axis,u))
        u=unit(np.cross(v,axis))
        r=radii[i] if isinstance(radii,list) else radii
        rows.append([p+r*(u*cos(tau*j/n)+v*sin(tau*j/n)) for j in range(n)])
    loft(rows,c if isinstance(c,list) else [c]*len(path),s)

def oval(p,r,c,n=12,h=7,s=.86):
    x,y,z=p
    a,b,d=r
    rows=[]
    for i in range(h+1):
        t=(i/h-.5)*3.10
        rows.append(ring(y+sin(t)*b,a*cos(t),d*cos(t),x,z,n))
    loft(rows,[c]*(h+1),s)

def seam(points,c,r=.006):
    tube(points,r,c,6,.7)

def write(name):
    data=bytearray()
    doc=dict(asset=dict(version="2.0",generator="Lost Spell • Tailor"),scene=0,
             scenes=[dict(nodes=list(range(len(parts))))],nodes=[],meshes=[],
             materials=[dict(name='Dyed linen',pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=.82))],
             accessors=[],bufferViews=[])
    def put(values,kind):
        arr=np.asarray(values,dtype='<f4')
        assert np.all(np.isfinite(arr))
        k=len(doc['accessors'])
        doc['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=arr.nbytes,target=34962))
        doc['accessors'].append(dict(bufferView=k,componentType=5126,count=len(arr),type=kind,
                                     min=arr.min(0).tolist(),max=arr.max(0).tolist()))
        data.extend(arr.tobytes())
        return k
    for key,(origin,p,ns,cs,uv) in parts.items():
        doc['nodes'].append(dict(name=key,mesh=len(doc['meshes']),translation=origin.tolist()))
        attrs=dict(POSITION=put(p,'VEC3'),NORMAL=put(ns,'VEC3'),COLOR_0=put(cs,'VEC3'),TEXCOORD_0=put(uv,'VEC2'))
        doc['meshes'].append(dict(name=key,primitives=[dict(attributes=attrs,material=0)]))
    doc['buffers']=[dict(byteLength=len(data))]
    header=json.dumps(doc,separators=(',',':')).encode()
    header+=b' '*(-len(header)%4)
    total=28+len(header)+len(data)
    (out/(name+'.glb')).write_bytes(struct.pack('<4s4I',b'glTF',2,total,len(header),0x4E4F534A)+header+
                                  struct.pack('<2I',len(data),0x004E4942)+data)
    print(name,sum(len(k[1])//3 for k in parts.values()),'triangles')

skin='edbf8e'
thread='efaf5e'
brass='ffc46a'
ink='21141e'
milk='fff1d7'
def cloak(k,dye):
    part("Coat",(0,.4,0))
    rows=[]; cs=[]
    for y,a,b,w,l,spin in [(.315,.447,.298,1,.32,0),(.304,.492,.336,1,.61,0),
            (.316,.51,.351,1,1.06,0),(.34,.50,.344,.94,1,0),(.58,.398,.285,.4,.9,.09),
            (.806,.322,.242,.20,.79,-.025),(.908,.331,.258,.15,.55,0),
            (.972,.342,.276,.16,.8,0),(.991,.337,.27,.16,.97,0),(.986,.304,.24,.16,.28,0)]:
        rows.append(ring(y,a,b,n=20,warp=lambda t:w*(.109*abs(cos(t))**13+.032*sin(3*t+.6)+.015*cos(6*t))-.028*max(0,cos(t))**4*(1-w),spin=spin))
        cs.append(tint(dye,l))
    loft(rows,cs,.54)
    # Stitches in the folded edge and repairs.
    if k==0:
        for y in (.374,.415,.456):
            x=-.315+(y-.4)*.35
            seam([(x-.026,y+.009,.238),(x+.023,y-.008,.268)],thread,.007)
    if k==1:
        waves=lambda a:.025*sin(a*4)-.034*cos(a*2)
        loft([ring(.795,.417,.31,warp=waves),ring(.803,.425,.313,warp=waves),
              ring(.83,.401,.305,warp=waves),ring(.952,.306,.289)],
             [tint(dye,.32),thread,tint(dye,1.34),tint(dye,.62)],.42)
        oval((0,.88,.292),(.066,.065,.028),'cd8848')
        oval((0,.883,.313),(.047,.048,.027),'ff9a42')
        oval((-.012,.90,.336),(.011,.01,.006),milk,8,4)
        for x,y,r in [(.28,.41,.031),(.205,.465,.019),(.32,.510,.017)]:
            z=.358*(1-(x/.47)**2)**.5-(y-.32)*.28+.012
            seam([(x,y-r,z+.009),(x,y+r,z-.009)],thread)
            seam([(x-r,y,z+r*.64),(x+r,y,z-r*.64)],thread)
        path=[(.055*cos(a),.861+.055*sin(a),-.313) for a in np.linspace(.83,5.45,13)]
        tube(path,[.003+.013*sin(pi*i/12) for i in range(13)],brass,6)
    if k==2: satchel(dye)
    part("Face",(0,1,0))
    oval((0,1.062,.015),(.271,.212,.248),skin,24,13,.97)
    part("Mouth",(0,1.025,.263))
    tube([(x,1.025,.265-1.6*x*x) for x in np.linspace(-.049,.049,11)],[.003]+[.009]*9+[.003],ink)
    for x,label in [(-1,'L'),(1,'R')]:
        part('Arm'+label,(x*.303,.831,0))
        path=[(x*a,y,z) for a,y,z in [(.288,.84,0),(.337,.79,.015),(.421,.65,.04),(.468,.515,.081),(.476,.478,.096)]]
        tube(path,[.039,.033,.028,.024,.026],[tint(skin,.48),tint(skin,.82),skin,skin,skin],10)
        oval((x*.475,.478,.099),(.042,.062,.044),skin)
        oval((x*.447,.483,.126),(.024,.036,.021),skin,9)
        part('Leg'+label,(x*.158,.411,0))
        tube([(x*.158,.108,0),(x*.158,.235,0),(x*.158,.42,0)],[.035,.033,.038],
             [tint(skin,.5),tint(skin,.9),tint(skin,.18)],10)
        sneaker(k,x,label)

def satchel(dye):
    brown='955034'
    edge='5e3030'
    # Broad diagonally draped strap.
    path=[(-.245,.903,-.186),(-.107,.789,-.255),(.148,.578,-.28),(.348,.408,-.18),
          (.434,.406,0),(.341,.408,.203),(.144,.57,.283),(-.104,.788,.255),(-.245,.91,.192)]
    for side in [-1,1]:
        seam([(x+.011*side,y+.013*side,z) for x,y,z in path],brown,.019)
    oval((.337,.416,.233),(.137,.149,.094),edge,12,8,.48)
    oval((.337,.419,.243),(.133,.139,.093),brown,12,8,.48)
    oval((.337,.477,.285),(.137,.092,.062),'b56638',12,7,.59)
    oval((.337,.421,.345),(.025,.026,.008),brass)
    x,z=.227,.345
    loft([ring(y,r,r,x,z,10) for y,r in [(.304,.029),(.314,.045),(.458,.044),(.476,.027),(.49,.023),(.493,.031),(.508,.031)]],
         ['397879','5cc7c3','39858d','98e9db','9fdfdf','e2fff6','80d0ca'])
    tube([(x,.508,z),(x,.54,z)],[.02,.025],'d48a52')
    tube([(x,.392,z),(x,.424,z)],.048,brown,12)
    seam([(.206,.326,.385),(.205,.374,.385)],'bcfff2',.004)
    for i in range(3):
        y=.85+.046*i
        tube([(0,y-.039,0),(0,y-.022,0),(0,y+.018,0),(0,y+.037,0)],
             [.311,.348,.346,.321],['ae441b','e36120','f58132','b84924'],24)
    for i in [-1,1]:
        tube([(.068*i,.902,-.317),(.066*i,.784,-.322),(.093*i,.642+.04*i,-.33)],.06,'ed6925',8)
        for j in range(3):
            x=.09*i+.031*(j-1)
            seam([(x,.65+.04*i,-.33),(x+.017*i,.602+.04*i,-.33)],'fc8d3c',.01)

def sneaker(k,side,label):
    x=.158*side
    part('Shoe'+label,(x,.115,0))
    upper=['bb3841','393356','458477'][k]
    trim=['77233a','db904b','204c47'][k]
    sole=['6a2838','282638','ae6133'][k]
    width=[.129,.119,.138][k]
    def footprint(y,r):
        row=[]
        for i in range(20):
            a=i*tau/20
            v=cos(a)
            z=.056+.219*r*np.sign(v)*abs(v)**.79
            row.append(V(x+width*r*np.sign(sin(a))*abs(sin(a))**.73*(1+.105*v),
                         y+.023*max(v,0)**6,z))
        return row
    base='eab173' if k==2 else 'fff0d7'
    loft([footprint(y,r) for y,r in [(0,.89),(.008,.99),(.024,1),(.026,1),(.053,1),(.059,.997),(.069,.964),(.074,.89)]],
         [sole,sole,sole,base,base,trim if k==1 else base,base,base],.47)
    # Rounded, slightly squared toe box, rising to a padded ankle.
    rows=[]; colors=[]
    heights=[[.123,.19,.202,.215,.189,.15,.139,.127,.101,.087],
             [.125,.194,.207,.218,.185,.15,.14,.132,.104,.083],
             [.116,.146,.165,.186,.181,.166,.157,.144,.118,.089]][k]
    for j,(z,r) in enumerate([(-.152,.48),(-.126,.75),(-.082,.87),(.012,.91),(.082,.98),(.145,.99),(.164,.99),(.208,.919),(.246,.69),(.265,.414)]):
        row=[]
        for a in np.arange(16)*tau/16:
            t=.5+.5*np.sign(cos(a))*abs(cos(a))**.67
            row.append(V(x-width*r*sin(a)*1.02,.045+(heights[j]-.045)*t,z))
        rows.append(row)
        colors.append(([trim,upper,milk,milk,upper,upper,upper,milk,milk,upper],
            [trim,upper,upper,upper,upper,upper,milk,milk,milk,milk],
            [trim,trim,upper,upper,upper,upper,trim,trim,trim,trim])[k][j])
    loft(rows,colors,.73)
    h=[.25,.226,.176][k]
    loft([ring(y,a,b,x,-.023,14) for y,a,b in [(.105,width*.91,.122),(h-.052,width*.88,.10),
            (h-.044,width*.93,.107),(h-.012,width*.93,.108),(h,width*.838,.095),(h-.002,.063,.067),(h-.026,.048,.052)]],
         [upper,upper,trim,trim,upper,milk,'392638'])
    # Padded tongue and three broad hand-tied laces.
    oval((x,h-.043,.062),(.058,.058,.038),upper)
    for j in range(3):
        y=[[.155,.181,.216],[.155,.18,.211],[.171,.182,.19]][k][j]
        z=.151-j*.034
        seam([(x-.078,y-.045,z-.007),(x-.062,y-.012,z-.004),(x-.034,y,z+.002),(x+.034,y,z+.007),(x+.062,y-.011,z+.011),(x+.078,y-.045,z+.013)],milk,.009 if k<2 else .012)
    for sign in [-1,1]:
        a=x+sign*width*.823
        if k==0:
            seam([(a,.074,-.04),(a,.119,.016),(a,.121,.05),(a,.085,.10)],upper,.011)
        if k==2:
            seam([(a,.085,-.096),(a,.106,-.03),(a,.095,.053),(a,.119,.085)],'88af93',.012)
        if k==1:
            for z in (.037,.093): oval((a,.107,z),(.009,.01,.01),brass,6,4)
    seam([(x,.09,-.154),(x,h-.041,-.133),(x,h+.013,-.118),(x,h-.006,-.094)],trim if k!=0 else upper,.014)

def hat(k,dye):
    global weight
    part('Hood',(0,1.036,0))
    rows=[]; cs=[]; ws=[]
    def section(x,y,z,rx,rz,angle,w,shade=1,warp=None):
        row=[]
        t=angle*pi/180
        for a in np.arange(24)*tau/24:
            r=rx*sin(a)*(1+.022*cos(5*a+.3))
            row.append(V(x+r*cos(t),y-r*sin(t)+(warp(a) if warp else 0),z+rz*cos(a)))
        rows.append(row); ws.append(w); cs.append(tint(dye,shade))
    if k==1:
        wave=lambda a: .044+.046*cos(6*a+.52)-.027*cos(2*a)-.018*sin(a)
        for r,y,shade in [(.28,1.076,.15),(.582,1.064,.41),(.615,1.078,.84),(.618,1.098,1.14),(.60,1.11,1.03),(.412,1.136,.86)]:
            section(0,y,0,r,.79*r,0,0,shade,wave)
        for a in np.arange(42)*tau/42:
            def stitch(t):
                return (.604*sin(t)*(1+.022*cos(5*t+.3)),1.110+wave(t),.478*cos(t))
            seam([stitch(a),stitch(a+.077)],thread,.005)
    else:
        wave=lambda a: .185*max(0,cos(a))**5+.021*cos(a*3+.7)+.024*sin(2*a-.2)
        for r,y,shade in [(.302,.931,.12),(.392,.905,.25),(.438,.914,.54),(.448,.933,1.12),(.432,.966,1.02)]:
            section(-.019,y,0,r,.865*r,0,0,shade,wave)
    section(-.008,1.199,0,.343,.302,0,0,.95,lambda a:.043*cos(3*a-.7))
    # Curved cone, swept along three distinct splines with a soft folding tip.
    curves=[
    [(.035,1.377,0,.276,.246,12,0),(.105,1.532,-.008,.207,.19,22,0),
     (.197,1.637,-.015,.153,.154,45,.02),(.275,1.684,-.02,.12,.126,74,.05),
     (.351,1.682,-.029,.106,.11,112,.10),(.425,1.58,-.03,.104,.102,145,.24),
     (.492,1.435,-.03,.094,.094,161,.48),(.535,1.27,-.024,.086,.085,173,.75),
     (.541,1.166,0,.111,.108,180,.9),(.525,1.074,.02,.088,.083,194,.98),(.506,1.027,.025,.031,.036,199,1)],
    [(.025,1.387,0,.262,.225,11,0),(.104,1.58,-.015,.181,.169,29,0),
     (.202,1.706,-.019,.117,.122,62,.03),(.25,1.726,-.023,.1,.107,93,.05),
     (.296,1.683,-.023,.088,.094,134,.16),(.405,1.551,-.026,.056,.067,98,.47),
     (.52,1.624,-.022,.044,.05,85,.74),(.575,1.504,-.013,.014,.018,157,1)],
    [(.045,1.383,-.02,.284,.254,14,0),(.124,1.531,-.048,.209,.211,35,.02),
     (.249,1.599,-.071,.153,.162,71,.09),(.364,1.598,-.088,.121,.131,107,.18),
     (.451,1.535,-.098,.101,.105,142,.32),(.485,1.437,-.108,.078,.08,177,.49),
     (.459,1.351,-.115,.061,.061,218,.66),(.392,1.321,-.12,.048,.049,265,.81),
     (.335,1.35,-.122,.037,.039,313,.9),(.331,1.4,-.124,.029,.031,374,.94),
     (.369,1.425,-.126,.021,.021,445,.98),(.394,1.398,-.127,.009,.009,519,1)]]
    for row in curves[k]: section(*row)
    loft(rows,cs,.48,ws)
    if k==1:
        weight=1
        seam([(.575,1.51,-.013),(.575,1.421,-.013)],'ab6631',.009)
        oval((.575,1.458,-.013),(.024,.019,.024),brass,9,5)
        star=[V(.575,1.348,.023),V(.575,1.348,-.053)]
        for i in range(10):
            r=.088 if i%2==0 else .043
            star.append(V(.575+r*sin(i*pi/5),1.348+r*cos(i*pi/5),-.013))
        surface(star,[(j,2+(i+1-j)%10,2+(i+j)%10) for i in range(10) for j in range(2)],
                [tint(brass),tint(brass)]+[tint('ef9e42')]*10,.12)
    if k==2:
        for a,b in [((-.259,1.308,.154),(-.477,1.431,.19)),((-.26,1.311,.143),(-.363,1.547,.159))]:
            a,b=np.array(a),np.array(b)
            tube([a,(a+b)*.5,b],[.012,.063,.003],['607836','a1bd56','d5db75'],5,.22)
        seam([(-.311,1.279,.126),(-.224,1.313,.190)],thread,.009)

for k,(name,dye) in enumerate([('Quiet','52577b'),('Stargazer','503875'),('Herbalist','2f6256')]):
    parts={}
    cloak(k,dye)
    hat(k,dye)
    write(name)
