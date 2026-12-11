"""Render RMp's original offline soundtrack. Optional developer tool.
No samples, MIDI or melodies from any existing game; runtime needs no Python.
Use Python 3 + ffmpeg (libvorbis) to regenerate OGG assets.
"""
from array import array
from pathlib import Path
import math
import random
import subprocess
import tempfile
import wave

RATE=24000
BPM=152
BEAT=60/BPM
BARS=16
LENGTH=round(RATE*BEAT*4*BARS)
TAU=math.tau
OUTPUT=Path(__file__).resolve().parents[1]/"assets/audio"
OUTPUT.mkdir(parents=True,exist_ok=True)
rng=random.Random(2178)


def hz(midi): return 440*2**((midi-69)/12)


def note(midi,duration,kind):
    frames=round(duration*RATE)
    samples=array("f")
    omega=TAU*hz(midi)
    for i in range(frames):
        t=i/RATE
        env=min(1,t*100)*min(1,(duration-t)*32)
        if kind=="bass":
            # Warm saw/sub with a kick-shaped sidechain envelope.
            p=omega*t
            val=math.tanh(2.2*(.67*math.sin(p)+.29*math.sin(2*p)+.16*math.sin(3*p)+.09*math.sin(5*p)))
            env*=.40+.6*(1-math.exp(-t*25))
        elif kind=="arp":
            p=omega*t+.12*math.sin(TAU*5*t)
            val=.7*math.sin(p)+.24*math.sin(2*p)+.11*math.sin(3*p)
            env*=math.exp(-t*4.5)
        elif kind=="pad":
            p=omega*t
            val=.58*math.sin(p)+.22*math.sin(p*1.003)+.16*math.sin(2*p)
            env*=min(1,t*4,(duration-t)*3)
        else: # distorted midrange lead
            p=omega*t
            val=math.tanh(2.8*(.62*math.sin(p)+.23*math.sin(2*p)+.12*math.sin(5*p)))
            env*=math.exp(-t*2.5)
        samples.append(val*env)
    return samples


def drum(kind):
    length={"kick":.25,"snare":.16,"hat":.067,"clank":.14}[kind]
    data=array("f");prev=0
    for i in range(round(length*RATE)):
        t=i/RATE;noise=rng.uniform(-1,1);hp=noise-prev;prev=noise
        if kind=="kick":
            phase=TAU*(46*t+95*(1-math.exp(-t*40))/40)
            v=math.sin(phase)*math.exp(-t*16)+.2*hp*math.exp(-t*110)
        elif kind=="snare":v=(.56*hp+.4*math.sin(TAU*181*t))*math.exp(-t*25)
        elif kind=="hat":v=(.48*hp+.14*math.sin(TAU*4311*t))*math.exp(-t*80)
        else:v=(.3*hp+.4*math.sin(TAU*296*t)+.3*math.sin(TAU*541*t))*math.exp(-t*28)
        data.append(v)
    return data


def empty():return [array("f",[0])*LENGTH,array("f",[0])*LENGTH]


def mix(stereo,data,start,volume,pan=0.0):
    start=round(start*RATE)
    gains=(volume*(1-pan*.65),volume*(1+pan*.65))
    for i,x in enumerate(data):
        p=(start+i)%LENGTH
        stereo[0][p]+=x*gains[0];stereo[1][p]+=x*gains[1]


def save(name, stereo):
    duration=len(stereo[0])
    pcm=array("h")
    for i in range(duration):
        # Click-free loop boundaries.
        f=min(1,i/180,(duration-1-i)/180)
        for ch in range(2):
            pcm.append(round(math.tanh(stereo[ch][i])*f*31000))
    with tempfile.TemporaryDirectory() as temp:
        f=Path(temp)/"mix.wav"
        with wave.open(str(f),"wb") as w:
            w.setnchannels(2);w.setsampwidth(2);w.setframerate(RATE);w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg","-v","error","-y","-i",str(f),"-c:a","libvorbis","-q:a","4",str(OUTPUT/(name+".ogg"))],check=True)


base=empty();boost=empty()
kick,snare,hat,clank=[drum(v) for v in ("kick","snare","hat","clank")]
chords=[33,33,36,31,33,40,36,38]  # original 8-bar harmonic cycle
motif=[0,7,12,15,14,7,3,10,0,10,12,19,15,14,7,3]
for bar in range(BARS):
    t=bar*4*BEAT
    root=chords[bar%len(chords)]
    for i in range(16):
        start=t+i*BEAT/4
        if i%4==0:mix(base,kick,start,.80)
        if i in (4,12):mix(base,snare,start,.48,-.12)
        if i%2==0:mix(base,hat,start,.20,.35 if i%4 else -.36)
        if i in (3,7,10,15):mix(boost,clank,start,.22,(-1)**i*.48)
        if i%2==0:
            pitch=root+([0,0,0,12,0,0,7,3][i//2])
            mix(base,note(pitch,BEAT*.43,"bass"),start,.31)
        mix(base,note(root+24+motif[(i+bar*3)%len(motif)],BEAT*.28,"arp"),start,.089,(-1)**i*.48)
        if i%2==0:
            mix(boost,note(root+12+[0,3,7,10,0,12,7,3][i//2],BEAT*.43,"lead"),start,.24,(-1)**i*.4)
        if i%2==1:mix(boost,hat,start,.18,-.25)
    for j,pitch in enumerate([root+12,root+15,root+19]):
        mix(base,note(pitch,BEAT*3.95,"pad"),t,.085,(-1)**j*.3)
    if bar%4==3:
        for i in range(4):mix(boost,drum("clank"),t+BEAT*(3+i*.25),.18,.15)
save("district09",base)
save("overdrive",boost)
# Loopable vehicle sounds, driven by playback pitch and level in the engine.
for name,fn in [
    ("motor",lambda t: .38*math.sin(TAU*48*t)+.2*math.sin(TAU*96*t)+.16*math.sin(TAU*144*t)+.045*rng.uniform(-1,1)),
    ("drift",lambda t: .30*rng.uniform(-1,1)+.14*math.sin(TAU*712*t)),
    ("boost",lambda t: .2*math.sin(TAU*132*t)+.14*math.sin(TAU*264*t)+.12*rng.uniform(-1,1)),
]:
    data=array("f",(fn(i/RATE) for i in range(RATE)))
    save(name,[data,data])
print("RMp original audio rendered:",OUTPUT)
