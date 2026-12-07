"""PDR concept, millimetres. pip install cadquery. Not manufacturing-ready."""
from pathlib import Path
import csv
import cadquery as cq

OUT=Path(__file__).resolve().parent
X=170; ID=236; OD=238; H=36; ZD=30
parts=[]; refs=[]
def box(l,w,h,x,y,z):
    return cq.Workplane('XY').box(l,w,h).translate((x,y,z)).val()
def ring(od,id,h,x,y,z):
    return cq.Workplane('XY').circle(od/2).circle(id/2).extrude(h).translate((x,y,z)).val()
def tube(l,w,h,t,x,y,z):
    return box(l,w,h,x,y,z).cut(box(l+2,w-2*t,h-2*t,x,y,z))
def put(name,s,rho,color):
    assert s.isValid() and s.Volume()>0,name
    parts.append((name,s,rho,color))
def ref(name,s,m,color):
    assert s.isValid(); refs.append((name,s,m,color))
wood=(.78,.61,.39); plywood=(.75,.57,.32); duct=(.25,.55,.65); metal=(.5,.52,.55)
put('main_box_spar',tube(580,16,20,1.5,0,0,-10),.60,plywood)
for sign in (-1,1):
    x=sign*X; side='L' if sign<0 else 'R'
    put(side+'_duct',ring(OD,ID,H,x,0,ZD),1.24,duct)
    put(side+'_motor_plate',box(38,38,3,x,0,1.5).cut(cq.Solid.makeCylinder(4,5,cq.Vector(x,0,-1))),.60,plywood)
    for sy in (-1,1):
        put(f'{side}_crossarm_{sy}',box(8,111,12,x,sy*63.5,-10),.16,wood)
    for j,(dx,dy) in enumerate(((119,0),(-119,0),(0,119),(0,-119))):
        put(f'{side}_duct_post_{j}',box(8,8,41,x+dx,dy,12.5),.16,wood)
    ref(side+'_motor_envelope',cq.Solid.makeCylinder(13.75,40,cq.Vector(x,0,3)),56,metal)
    ref(side+'_adapter_envelope',cq.Solid.makeCylinder(6.5,11,cq.Vector(x,0,43)),0,metal)
    ref(side+'_rotor_sweep_reference',cq.Solid.makeCylinder(114,1,cq.Vector(x,0,53.5)),19.2,(.88,.68,.22))
    put(side+'_ESC_tray',box(46,29,1.5,sign*85,0,.75),.60,plywood)
    ref(side+'_ESC',box(42,25,8,sign*85,0,5.5),19,(.18,.18,.22))
put('battery_tray',box(46,120,2,0,0,1),.60,plywood)
ref('battery_105x33x22',box(33,105,22,0,0,13),166,(.20,.30,.52))
p=box(60,60,3,0,0,-34.5).cut(cq.Solid.makeCylinder(5.5,5,cq.Vector(0,0,-37)))
put('payload_platform',p,.60,plywood)
for sy in (-1,1):
    put(f'payload_hanger_{sy}',box(60,3,13,0,sy*6.5,-26.5),.60,plywood)
ref('payload_200g',ring(48,11,15,0,0,-51),200,metal)
for sx in (-1,1):
    put(f'landing_leg_{sx}',box(12,12,42,sx*95,0,-41),.16,wood)
    put(f'landing_foot_{sx}',box(12,100,3,sx*95,0,-63.5),.60,plywood)
allow=[('avionics',15,0,0,5),('wiring_and_connectors',12,0,0,-5),('fasteners_adhesives_straps',15,0,0,-10)]
assembly=cq.Assembly(name='Twin_duct_PDR_concept')
for name,s,rho,c in parts: assembly.add(s,name=name,color=cq.Color(*c))
assembly.save(str(OUT/'Airframe_Structure.step'))
for name,s,m,c in refs: assembly.add(s,name=name,color=cq.Color(*c,.25 if 'sweep' in name else 1.0))
assembly.save(str(OUT/'Airframe_Assembly_Envelope.step'))
rows=[]
for name,s,rho,c in parts:
    p=s.Center(); rows.append((name,'CAD volume x assumed density',s.Volume()/1000*rho,p.x,p.y,p.z))
for name,s,m,c in refs:
    p=s.Center(); rows.append((name,'source or provisional mass',m,p.x,p.y,p.z))
for name,m,x,y,z in allow: rows.append((name,'allowance',m,x,y,z))
with (OUT/'mass_budget.csv').open('w',newline='') as f:
    w=csv.writer(f); w.writerow(['Part','Basis','Mass_g','CoG_X_mm','CoG_Y_mm','CoG_Z_mm']); w.writerows(rows)
M=sum(r[2] for r in rows); cg=[sum(r[2]*r[i] for r in rows)/M for i in (3,4,5)]
compound=cq.Compound.makeCompound([s for _,s,_,_ in parts+refs]); bb=compound.BoundingBox()
I=(16*20**3-13*17**3)/12; E=6000; span=340; load=1.25*(M+120)*.00980665
stress=(load*span/4)*10/I; defl=load*span**3/(48*E*I)
with (OUT/'checks.txt').open('w') as f:
    f.write(f'CAD outer envelope W,D,H = {bb.xlen:.2f}, {bb.ylen:.2f}, {bb.zlen:.2f} mm (guide excluded)\n')
    f.write(f'Structure mass = {sum(r[2] for r in rows[:len(parts)]):.2f} g\n')
    f.write(f'Empty aircraft = {M-200:.2f} g; aircraft with payload = {M:.2f} g; with guide = {M+120:.2f} g\n')
    f.write(f'Aircraft CG = {cg}; test-guide CG unknown\n')
    f.write(f'Per-rotor hover/1.25 peak = {(M+120)*.00980665/2:.3f}, {load/2:.3f} N\n')
    f.write(f'Beam ideal I={I:.2f} mm^4; stress={stress:.3f} MPa; deflection={defl:.3f} mm at E={E} MPa (assumed)\n')
    f.write('CAD envelopes and simple beam screening only. No joints/holes/fastener, torsion, landing impact, duct vibration, FEA or actual flight validation.\n')
for fn in ['Airframe_Structure.step','Airframe_Assembly_Envelope.step']:
    obj=cq.importers.importStep(str(OUT/fn)); assert all(v.isValid() for v in obj.solids().vals()); print(fn,len(obj.solids().vals()))
print((OUT/'checks.txt').read_text())
