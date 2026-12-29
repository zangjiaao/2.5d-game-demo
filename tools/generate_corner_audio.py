"""Rebuild original Beauty Corner mono PCM effects using only Python's stdlib."""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets/audio/corner"
OUT.mkdir(exist_ok=True)
rng = random.Random(827)
sin, exp, tau = math.sin, math.exp, math.tau


def save(name, samples, loop=False):
    if loop:
        # Overlap the tail onto the start to avoid a click at the loop seam.
        n = RATE // 4
        for i in range(n):
            a = i / n * math.pi / 2
            samples[i] = samples[i-n] * math.cos(a) + samples[i] * sin(a)
        del samples[-n:]
    gain = 28000 / max(map(abs, samples))
    with wave.open(str(OUT / (name + ".wav")), "wb") as wav:
        wav.setparams((1, 2, RATE, 0, "NONE", "NONE"))
        wav.writeframes(b"".join(struct.pack("<h", int(x * gain)) for x in samples))


wind, rain, sheltered, fire = [], [], [], []
low = rumble = mid = wall = crack = drop = 0
for i in range(RATE * 8 + RATE // 4):
    t = i / RATE
    noise = rng.uniform(-1, 1)
    low += .075 * (noise - low)
    rumble += .016 * (low - rumble)
    mid += .52 * (noise - mid)
    wind.append((low - rumble) * (.65 + .22*sin(2*t) + .12*sin(5.1*t)))
    drop = rng.random() if rng.random() < .003 else drop * .987
    rain.append(.45*mid + .11*noise + drop*sin(9400*t)*.42)
    wall += .12 * (rain[-1] - wall)
    sheltered.append(wall)
    crack = rng.random() if rng.random() < .00065 else crack * .991
    fire.append(.65*rumble + .12*low + crack*rng.uniform(-1, 1))

for name, data in zip(("wind", "rain", "sheltered", "fire"), (wind, rain, sheltered, fire)):
    save(name, data, True)

for wood in (False, True):
    step = []
    for i in range(RATE // 3):
        t = i / RATE
        grit = rng.uniform(-1, 1)
        heel = sin(tau*103*t)*exp(-35*t)
        toe = max(0, t-.076)
        tap = grit * (exp(-60*t) + .48*sin(180*toe)*exp(-45*toe))
        body = sin(tau*172*t) + .38*sin(tau*297*t)
        step.append(heel + (.66*body*exp(-21*t) + .25*tap if wood else 1.15*tap))
    save("wood" if wood else "stone", step)

door = []
for i in range(RATE):
    t = i / RATE
    noise = rng.uniform(-1, 1)
    phase = tau*(305*t - 88*t*t) + .8*sin(73*t)
    hinge = (sin(phase) + .35*sin(2*phase) + .28*noise) * sin(math.pi*t)**3
    latch = noise*exp(-58*t) + sin(1100*t)*exp(-38*t)
    u = max(0, t-.69)
    door.append(latch + .37*hinge + 1.6*sin(523*u)*exp(-22*u))
save("door", door)
