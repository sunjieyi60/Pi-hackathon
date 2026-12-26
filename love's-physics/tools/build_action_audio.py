"""Offline edits of the supplied Kenney foley. Run from the Godot project."""
from pathlib import Path
import json, subprocess, hashlib
import numpy as np
from scipy.signal import butter, sosfilt, resample
from scipy.io.wavfile import write

RATE = 48000
PACK = Path("../云端邮局-音画补充包/SFX/impact-sounds")
OUT = Path("assets/audio/actions")
OUT.mkdir(parents=True, exist_ok=True)
manifest, variants = {}, {}
cache = {}
def read(name):
    if name not in cache:
        raw = subprocess.check_output(["ffmpeg","-v","error","-i",str(PACK/(name+".ogg")),"-f","f32le","-ar",str(RATE),"-ac","1","-"])
        x = np.frombuffer(raw,dtype="<f4").astype(float)
        hit = np.flatnonzero(np.abs(x)>max(0.0001,np.max(np.abs(x))*0.025))
        if hit.size: x = x[max(0,int(hit[0])-96):]
        cache[name] = x
    return cache[name].copy()
def filt(x,lo=100,hi=6500):
    return sosfilt(butter(2,[lo,hi],btype="bandpass",fs=RATE,output="sos"),x)
def cut(name,seconds,lo=100,hi=6500):
    x = filt(read(name),lo,hi)[:int(seconds*RATE)]
    x /= max(0.001,np.max(np.abs(x)))
    return x
def air(i,seconds,reverse=False):
    x = read("footstep_carpet_%03d"%i)
    x = x[int(.018*RATE):int(.13*RATE)]
    x = filt(x,550,5200)
    if reverse: x = x[::-1]
    x = resample(x,int(seconds*RATE))
    x *= np.sin(np.linspace(0,np.pi,len(x)))**1.5
    return x/max(.001,np.max(np.abs(x)))
def mix(*layers):
    n=max(int(delay*RATE)+len(x) for x,gain,delay in layers)
    result=np.zeros(n)
    for x,gain,delay in layers:
        start=int(delay*RATE);result[start:start+len(x)]+=x*gain
    return result
def save(name,x,sources):
    x-=np.mean(x)
    fade_in=min(48,len(x)//4);fade_out=min(720,len(x)//4)
    x[:fade_in]*=np.linspace(0,1,fade_in)
    x[-fade_out:]*=np.linspace(1,0,fade_out)
    x=np.tanh(x*1.15)
    x*=.60/max(.001,np.max(np.abs(x)))
    path=OUT/(name+".wav")
    write(path,RATE,(x*32767).astype("<i2"))
    manifest[name]={"sources":sources,"duration":round(len(x)/RATE,4),"peak_db":-4.44,"sha256":hashlib.sha256(path.read_bytes()).hexdigest()}
    return "actions/"+name
def event(name,i,x,sources):
    key=save(name+"_"+str(i),x,sources)
    variants.setdefault(name,[]).append(key)
for i in range(3):
    foot="footstep_concrete_%03d"%i
    carpet="footstep_carpet_%03d"%i
    soft="impactSoft_medium_%03d"%i
    metal="impactMetal_light_%03d"%i
    glass="impactGlass_light_%03d"%i
    wood="impactWood_light_%03d"%i
    punch="impactPunch_medium_%03d"%i
    plank="impactPlank_medium_%03d"%i
    for material,prefix in {"stone":"concrete","wood":"wood","grass":"grass","snow":"snow","cloth":"carpet"}.items():
        source="footstep_"+prefix+"_%03d"%i
        event("step_"+material,i,cut(source,.11 if material!="snow" else .14,130,5100),[source])
        event("land_"+material,i,mix((cut(soft,.115,85,4200),.75,0),(cut(source,.10,180,5100),.35,.004)),[soft,source])
        event("heavy_"+material,i,mix((cut(soft,.17,65,4400),.8,0),(cut(punch,.12,70,1300),.28,0),(cut(source,.12,180,5100),.3,.004)),[soft,punch,source])
    event("jump",i,mix((cut(foot,.065,230,4800),.7,0),(air(i,.12,True),.28,.008)),[foot,carpet])
    event("head",i,mix((cut(soft,.09,130,4200),.7,0),(air(i,.1,True),.3,.004)),[soft,carpet])
    event("lock",i,mix((cut(metal,.085,150,2600),.65,0),(cut(glass,.095,600,4100),.28,.004)),[metal,glass])
    event("unlock",i,mix((cut(wood,.065,250,4400),.4,0),(air(i,.085),.3,0)),[wood,carpet])
    event("wave",i,mix((cut(punch,.135,65,1900),.7,0),(air(i,.205),.65,.005)),[punch,carpet])
    event("hook",i,mix((cut(metal,.095,300,5300),.65,0),(air(i,.08),.18,0)),[metal,carpet])
    event("release",i,mix((cut(wood,.04,400,3600),.3,0),(air(i,.10),.5,0)),[wood,carpet])
    event("reel",i,air(i,.08)*.5,[carpet])
    event("hand",i,mix((cut(wood,.065,180,3400),.35,0),(cut(carpet,.085,200,4200),.6,0)),[wood,carpet])
    event("hand_release",i,air(i,.08)*.4,[carpet])
    event("spring",i,mix((cut(plank,.085,170,3900),.55,0),(air(i,.18,True),.65,.005)),[plank,carpet])
    event("boost",i,air(i,.16,True),[carpet])
    event("pickup",i,mix((cut(soft,.07,180,3300),.55,0),(cut(carpet,.09,250,4200),.5,.002)),[soft,carpet])
    event("putdown",i,mix((cut(wood,.095,100,4100),.6,0),(cut(soft,.10,90,2600),.4,0)),[wood,soft])
    event("throw",i,air(i,.15)*.8,[carpet])
    event("object_land",i,mix((cut(wood,.14,70,4200),.6,0),(cut(soft,.12,80,2200),.4,0)),[wood,soft])
    event("collapse",i,mix((cut(plank,.18,120,4300),.7,0),(cut(wood,.09,250,5200),.25,.03)),[plank,wood])
    event("board",i,cut(wood,.065,180,4100),[wood])
    event("death",i,mix((cut(soft,.055,100,1600),.3,0),(air(i,.24),.6,0),(cut(glass,.08,900,4600),.16,.025)),[soft,carpet,glass])
OUT.joinpath("sources.json").write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding="utf8")
Path("action_sounds.gd").write_text("extends RefCounted\n# Edited local foley, see tools/build_action_audio.py and actions/sources.json.\nconst VARIANTS := "+json.dumps(variants,ensure_ascii=False,indent="\t")+"\n",encoding="utf8")
print("Baked",len(manifest),"short foley clips")
