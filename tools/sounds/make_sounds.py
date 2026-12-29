"""Makes the game's sounds from nothing: no recordings, so nobody to credit and nothing to license.

Needs Python 3 with numpy, and ffmpeg. From the project folder:

    python3 tools/sounds/make_sounds.py [--only=superbike,wind_low]

Engines go in game/sound/engines/<name>/ as on_<rpm>.ogg (pulling) and off_<rpm>.ogg (throttle shut), the rest in
game/sound/effects/. To use real recordings instead, put files named like that in the same folders: see cut_loop.py.

An engine is worked out from the angles at which its cylinders fire: each lets a pulse of pressure into the exhaust, which
rings in the pipes and the silencer. Uneven gaps between them are what makes a V4 or a twin growl and a four scream.
All loops have no seam: whatever runs past the end wraps round to the start. The same run gives the same sounds.
"""
import argparse
import os
import subprocess
import tempfile
import wave
import zlib

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "sound")
rng = np.random.default_rng(1)

# ---------------------------------------------------------------- engines

# fires: crank degrees (of 720) at which the cylinders fire. top: revs a minute at full revs. pipe: metres of exhaust, of one
# cylinder and then of all together. body: the tones of silencer and airbox (Hz, strength). uneven: how different
# the cylinders are. rasp: hard edges. low: how much deep push.
ENGINES = {
    # A V4 with a crank that fires in two close pairs: deep and rough.
    "superbike": dict(fires=(0, 90, 290, 380), top=14500, pipe=(0.42, 0.95), body=((115, 1.0), (240, .9), (520, .7), (1150, .5), (2600, .3)), uneven=.14, rasp=.75, low=1.0),
    # Four in a row, evenly: a howl.
    "superstock": dict(fires=(0, 180, 360, 540), top=14000, pipe=(0.38, 0.8), body=((150, .8), (330, .9), (760, .8), (1500, .6), (3200, .35)), uneven=.10, rasp=.7, low=.7),
    # The same but smaller, and revving higher: a scream.
    "supersport": dict(fires=(0, 180, 360, 540), top=16000, pipe=(0.33, 0.66), body=((190, .6), (430, .8), (980, .9), (2000, .7), (3900, .4)), uneven=.07, rasp=.65, low=.5),
    # Two cylinders, unevenly: a flat drone with a beat in it.
    "sportbike": dict(fires=(0, 270), top=10800, pipe=(0.5, 1.05), body=((95, 1.0), (205, 1.0), (460, .7), (1050, .45), (2300, .25)), uneven=.10, rasp=.7, low=1.0),
    # Three cylinders and hardly any silencer.
    "sidecar": dict(fires=(0, 240, 480), top=13500, pipe=(0.4, 0.75), body=((130, .8), (290, 1.0), (640, .8), (1300, .7), (2900, .45)), uneven=.12, rasp=.95, low=.8),
    # A single small two-stroke, which fires every time round: a thin, ringing buzz.
    "kart": dict(fires=(0, 360), top=13800, pipe=(0.28, 0.62), body=((210, .6), (520, .9), (1250, 1.0), (2500, .8), (4300, .45)), uneven=.04, rasp=.95, low=.4),
    # One big cylinder from a lawnmower, with a bent tin for a silencer: every bang on its own.
    "trolley": dict(fires=(0,), top=6200, pipe=(0.3, 0.55), body=((105, 1.0), (260, 1.0), (590, .8), (1400, .5), (2900, .35)), uneven=.05, rasp=.9, low=.9),
    # Ten small cylinders, evenly, through short pipes with nothing in the way: a howl that goes up to a shriek.
    "grand_prix": dict(fires=tuple(72 * i for i in range(10)), top=17500, pipe=(0.24, 0.5), body=((240, .5), (560, .8), (1300, 1.0), (2700, .85), (4800, .45)), uneven=.06, rasp=.85, low=.45),
    # A big V8 that fires unevenly from side to side, with open pipes out of its flank: a deep, throbbing roar.
    "stock_car": dict(fires=(0, 82, 180, 278, 360, 442, 540, 638), top=9200, pipe=(0.55, 1.15), body=((80, 1.0), (170, 1.0), (380, .8), (900, .55), (2100, .35)), uneven=.17, rasp=.9, low=1.0),
}
# Where the loops are, as shares of the top revs. The game bends each to the revs in between.
ON = (.12, .21, .32, .45, .6, .78, 1.0)
OFF = (.21, .38, .6, .85)
SECONDS = 1.7


def engine(name, share, pulling):
    e = ENGINES[name]
    rpm = share * e["top"]
    over = 2                                    # worked out at twice the rate, so that hard edges stay clean
    turns = max(round(SECONDS * rpm / 120.0), 8)  # times round all cylinders
    n = round(turns * 120.0 / rpm * RATE)
    rpm = turns * 120.0 * RATE / n              # exactly what fits
    m = n * over
    rate = RATE * over
    per = m / turns                             # samples for one time round
    idle = share < .15
    count = len(e["fires"])
    # The cylinders are never quite alike, always in the same way for one engine; and no two bangs are.
    own = np.random.default_rng(zlib.crc32(name.encode()))
    loud = 1.0 + own.uniform(-1, 1, count) * e["uneven"]
    late = own.uniform(0, .00025, count)
    wobble = .13 if idle else (.045 if pulling else .2)
    long = min(max(105.0 / (6.0 * rpm), .0011), .0045) * (1.0 if pulling else 1.35)
    rise = long * (.10 if pulling else .2)

    t = np.arange(int(long * 5 * rate)) / rate
    push = (t / rise) * np.exp(1 - t / rise) + .5 * (t / (long * .3)) * np.exp(1 - t / (long * .3)) * e["low"]
    suck = (t / (long * .9)) * np.exp(1 - t / (long * .9)) * .33
    pulse = push - suck
    pulse -= pulse.mean()

    bangs = np.zeros(m)
    flow = np.zeros(m)                          # how much gas is rushing out
    gulps = np.zeros(m)                         # and in
    env = np.exp(-t / (long * .8)) * (1 - np.exp(-t / rise))
    # It never turns quite evenly.
    slow = [(k, rng.uniform(.3, 1), rng.random()) for k in range(1, 12)]
    for turn in range(turns):
        for c, angle in enumerate(e["fires"]):
            hit = loud[c] * (1.0 + rng.normal() * wobble)
            drift = sum(a / k * np.sin(2 * np.pi * (k * turn / turns + p)) for k, a, p in slow) * (.05 if idle else .035)
            at = (turn + drift + angle / 720.0) * per + (late[c] + rng.normal() * .00001 * (8 if idle else 1)) * rate
            _lay(bangs, pulse * hit, at)
            _lay(flow, env * hit, at)
            _lay(gulps, pulse * loud[c], at + per * .5)

    f = np.fft.rfftfreq(m, 1.0 / rate)
    w = 2j * np.pi * f
    # The pipes: what arrives at an open end comes back upside down, a little duller each time.
    short, whole = e["pipe"]
    heat = 520.0 if pulling else 430.0          # speed of sound in hot gas (m/s)
    pipes = 1.0
    for length, back, dull in ((short, .42, 3800.0), (whole, .5, 2200.0)):
        pipes = pipes / (1.0 + back / (1 + (f / dull) ** 2) * np.exp(-w * 2 * length / heat))
    body = .3 + sum(a * _ring(f, c, 2.2) for c, a in e["body"])
    dark = 1.0 / np.sqrt(1 + (f / (6500.0 if pulling else 2400.0)) ** 4)
    exhaust = np.fft.irfft(np.fft.rfft(bangs) * pipes * body * dark, m)
    exhaust /= _rms(exhaust)

    # Gas rushing through, in time with the bangs.
    hiss = np.fft.irfft(np.fft.rfft(rng.normal(size=m) * flow) * body * (f / 900.0) / (1 + (f / 900.0) ** 2) ** .5 / np.sqrt(1 + (f / 7500.0) ** 4), m)
    hiss /= _rms(hiss)
    # The airbox: a hollow roar under the rider's chin.
    airbox = np.fft.irfft(np.fft.rfft(gulps + rng.normal(size=m) * flow * .3) * (_ring(f, 210.0, 1.6) + .7 * _ring(f, 390.0, 2.0)), m)
    airbox /= _rms(airbox)
    # Chain, cams and gears: a thin whine that goes up with the revs.
    turn_t = np.arange(m) / m * turns
    whine = sum(a * np.sin(2 * np.pi * (round(o * turns) / turns * turn_t + p)) for o, a, p in ((17.0, 1.0, .1), (34.0, .4, .6), (23.5, .5, .3), (46.0, .25, .8)))
    whine *= 1 + .3 * np.sin(2 * np.pi * turn_t * 2)
    whine /= _rms(whine)

    if pulling:
        out = exhaust + hiss * (.16 + .16 * share) + airbox * (.5 - .2 * share) + whine * .02
        out = _hard(out, .55 + e["rasp"] * (.5 + .8 * share))
    else:
        out = exhaust + hiss * .22 + airbox * .25 + whine * .07
        out = _hard(out, .45)
    spectrum = np.fft.rfft(out)
    for again in range(2):
        spectrum *= _balance(f, spectrum, e, share, pulling, rpm * count_per_turn(e))
    spectrum *= (f / 45.0) ** 2 / (1 + (f / 45.0) ** 2) * (1 + .5 * e["low"] * _ring(f, 95.0, 1.2))
    spectrum[f >= RATE * .5 * .96] = 0.0
    return np.fft.irfft(spectrum[:n // 2 + 1], n) / over, rpm


def count_per_turn(e):
    """Bangs a second for each rev a minute."""
    return len(e["fires"]) / 120.0


def _balance(f, spectrum, e, share, pulling, bangs):
    """Brings low and high tones towards what recordings of engines have, an octave at a time, and leaves the fine detail."""
    points = np.geomspace(40, 16000, 60)
    # Decibels by octave at full revs: bright, with the most between the bangs' own tone and 2 kHz.
    want = np.interp(np.log2(points), np.log2([40, 100, 200, 400, 800, 1600, 3200, 6400, 16000]), [-16, -9, -6, -4, -2 + 2 * e["rasp"], -2 + 2 * e["rasp"], -5 + 2 * e["rasp"], -12, -26])
    want += e["low"] * 4 * np.exp(-np.log2(points / 140.0) ** 2)
    high = np.maximum(np.log2(points / 500.0), 0)
    want -= high * (1.0 - share) * 2.6 + high * (0.0 if pulling else 2.4)
    power = np.abs(spectrum) ** 2
    have = np.zeros(points.size)
    for i, p in enumerate(points):
        near = (f > p / 1.6) & (f < p * 1.6)
        have[i] = 10 * np.log10(power[near].sum() + 1e-12)
    gain = want - have
    gain -= np.interp(np.log2(400), np.log2(points), gain)
    gain = np.clip(gain * .85, -22, 22)
    gain = np.where(points < bangs * .7, np.minimum(gain, 6.0), gain)   # Nothing much is below their own tone.
    return 10 ** (np.interp(np.log2(np.maximum(f, 20.0)), np.log2(points), gain) / 20)


def _lay(track, sound, at):
    """Adds a sound at a place between two samples, round the end."""
    first = int(np.floor(at))
    part = at - first
    track_at = (first + np.arange(sound.size + 1)) % track.size
    np.add.at(track, track_at, np.append(sound, 0) * (1 - part) + np.append(0, sound) * part)


def _ring(f, centre, narrow):
    return 1.0 / np.sqrt(1 + (narrow * (f / centre - centre / np.maximum(f, 1.0))) ** 2)


def _hard(x, drive):
    """Louder than fits: squeezed, a little more on one side, which gives the even tones of a real exhaust."""
    x = x / _rms(x) * drive
    return np.tanh(x + .18 * x * x)


def _rms(x):
    return np.sqrt(np.mean(x ** 2)) + 1e-12


# ---------------------------------------------------------------- parts of the rest

def noise(seconds, curve):
    """Noise that loops, its loudness by frequency (Hz) given by curve(array)."""
    n = int(seconds * RATE)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    spectrum = curve(np.maximum(f, 1.0)) * np.exp(2j * np.pi * rng.random(f.size))
    spectrum[0] = 0.0
    out = np.fft.irfft(spectrum, n)
    return out / _rms(out)


def band(low, high, slope=0.0, steep=2):
    """A curve that lets low to high Hz through; slope -0.5 is pink, -1 brown."""
    return lambda f: (f / low) ** slope / np.sqrt((1 + (low / f) ** (2 * steep)) * (1 + (f / high) ** (2 * steep)))


def peaks(centres, narrow=18.0):
    return lambda f: sum(a / (1 + ((f - c) / (c / narrow)) ** 2) for c, a in centres)


def swell(seconds, waves, low, high=1.0):
    """A slow loudness that loops: about this many waves over the loop, from low to high."""
    n = int(seconds * RATE)
    t = np.arange(n) / n
    out = np.zeros(n)
    for k in range(1, waves + 1):
        out += np.sin(2 * np.pi * (k * t + rng.random())) * rng.uniform(.4, 1.0)
    out = (out - out.min()) / (out.max() - out.min())
    return low + (high - low) * out


def grains(seconds, count, low, high, short, long, spread=1.0):
    """Many tiny knocks at random, each with a pitch of its own: gravel, drops, bits of plastic. Loops."""
    out = np.zeros(int(seconds * RATE))
    for _ in range(count):
        length = rng.uniform(short, long)
        t = np.arange(int(length * 6 * RATE)) / RATE
        pitch = low * (high / low) ** rng.random()
        hit = np.sin(2 * np.pi * pitch * t + rng.random() * 6) * np.exp(-t / length) * (1 - np.exp(-t * 9000))
        _lay(out, hit * rng.random() ** (1 + spread), rng.random() * out.size)
    return out / _rms(out)


def fall(seconds, decay, attack=.001):
    t = np.arange(int(seconds * RATE)) / RATE
    return (1 - np.exp(-t / attack)) * np.exp(-t / decay)


def modes(seconds, tones):
    """Something struck: (Hz, loudness, seconds it rings)."""
    t = np.arange(int(seconds * RATE)) / RATE
    return sum(a * np.sin(2 * np.pi * f * t + rng.random() * 6) * np.exp(-t / d) for f, a, d in tones)


def both(make):
    """Left and right, each with chances of its own."""
    return np.stack([make(), make()], axis=1)


def close(x, seconds=.02):
    """Ends a sound that does not loop softly."""
    n = int(seconds * RATE)
    x[-n:] = (x[-n:].T * np.linspace(1, 0, n)).T
    return x


# ---------------------------------------------------------------- loops

def wind_low():
    s = 9.0
    return both(lambda: noise(s, band(35, 190, -.5)) * swell(s, 14, .55) + noise(s, band(150, 520, -.6)) * .4 * swell(s, 30, .3))


def wind_high():
    s = 11.0
    return both(lambda: noise(s, band(420, 3400, -.75)) * swell(s, 25, .7) + noise(s, peaks(((620, 1), (890, .6)), 4)) * .35 * swell(s, 16, .2))


def tyre_road():
    s = 7.0
    return both(lambda: noise(s, band(90, 420, -.4)) + noise(s, band(700, 1900, -.6)) * .35 + grains(s, 1500, 500, 2200, .0006, .002) * .18)


def tyre_wet():
    s = 8.0
    return both(lambda: noise(s, band(1800, 9500, -.35)) * swell(s, 40, .75) + grains(s, 1800, 1500, 6000, .0008, .003) * .3)


def tyre_gravel():
    s = 6.0
    return both(lambda: grains(s, 9000, 350, 4200, .0006, .004, 2.0) + noise(s, band(130, 700, -.5)) * .6 * swell(s, 60, .4))


def tyre_grass():
    s = 6.0
    return both(lambda: noise(s, band(300, 2600, -.7)) * swell(s, 70, .35) + noise(s, band(45, 160, -.4)) * .8 * swell(s, 45, .2))


def tyre_slide():
    """Rubber that lets go: stick and slip, a rough tone that wanders a little."""
    s = 5.0
    n = int(s * RATE)
    t = np.arange(n) / n
    wander = sum(rng.uniform(.3, 1) * np.sin(2 * np.pi * (k * t + rng.random())) / k for k in range(3, 24)) * 1.1
    out = np.zeros(n)
    for tone, loud in ((690, 1.0), (1035, .5), (1390, .5), (2080, .25)):
        out += loud * np.sin(2 * np.pi * round(tone * s) * t + wander * tone / 260)
    out = out / _rms(out) * (.6 + .4 * noise(s, band(5, 60)).clip(-1.5, 1.5))
    return out * .6 + noise(s, band(500, 3200, -.5)) * .8


def scrape():
    """Metal and plastic along the road."""
    s = 4.0
    rough = np.abs(noise(s, band(12, 90, -.3)))
    return (noise(s, peaks(((780, .8), (1330, 1), (2150, .9), (3420, .7), (5200, .4)), 7)) * rough
        + noise(s, band(200, 6500, -.6)) * .45 * rough + grains(s, 900, 900, 5500, .001, .008, 2.0) * .3)


def rattle():
    """A wire basket on small hard wheels: everything in it jumps, and one wheel squeaks."""
    s = 6.0
    n = int(s * RATE)
    t = np.arange(n) / n
    shake = swell(s, 50, .35)
    squeak = np.zeros(n)
    for tone, loud in ((2350, 1.0), (3525, .4), (4710, .25)):
        squeak += loud * np.sin(2 * np.pi * round(tone * s) * t + 5.0 * np.sin(2 * np.pi * 21 * t))
    squeak *= np.maximum(np.sin(2 * np.pi * 42 * t), 0) ** 6 * swell(s, 9, .2)
    return both(lambda: (grains(s, 2600, 1700, 7200, .002, .014, 2.0) + grains(s, 900, 420, 1500, .003, .012) * .5) * shake) + squeak[:, None] * .3


def rain():
    s = 13.0
    return both(lambda: noise(s, band(700, 9000, -.45)) * swell(s, 7, .8) * .7 + grains(s, 5200, 900, 6500, .0008, .004, 2.0) * .45
        + noise(s, band(120, 500, -.5)) * .18)


# ---------------------------------------------------------------- once

def crash():
    s = 1.5
    n = int(s * RATE)
    out = noise(s, band(35, 170, -.3)) * fall(s, .10) * 1.6
    out += noise(s, band(250, 5500, -.5)) * fall(s, .045) * 1.3
    out += modes(s, ((214, .5, .16), (371, .45, .2), (623, .4, .17), (1012, .3, .14), (1587, .25, .12), (2744, .15, .08))) * .7
    for _ in range(46):                         # Bits coming off.
        at = int(min(rng.exponential(.28), s - .1) * RATE)
        bit = noise(.08, band(700, 7000, -.4)) * fall(.08, rng.uniform(.004, .02)) * rng.uniform(.1, .6)
        end = min(at + bit.size, n)
        out[at:end] += bit[:end - at]
    return close(np.tanh(out * .8))


def thud():
    s = .5
    return close(noise(s, band(38, 130, -.2)) * fall(s, .07, .003) * 1.4 + noise(s, band(200, 1100, -.7)) * fall(s, .03) * .5
        + modes(s, ((62, .9, .09), (410, .1, .05), (930, .06, .04))))


def knock():
    s = .45
    return close(noise(s, band(150, 2500, -.5)) * fall(s, .018) * 1.3 + modes(s, ((187, .8, .05), (452, .5, .05), (905, .3, .035), (1710, .15, .02))))


def splash():
    s = 1.9
    t = np.arange(int(s * RATE)) / RATE
    out = noise(s, band(60, 350, -.4)) * fall(s, .16, .01) * 1.5 + noise(s, band(500, 7500, -.5)) * fall(s, .38, .03)
    drops = np.zeros(t.size)
    for _ in range(160):
        at = int((.12 + rng.random() ** .8 * 1.5) * RATE)
        d = np.arange(int(.05 * RATE)) / RATE
        hit = np.sin(2 * np.pi * (rng.uniform(500, 2300) * d + 6000 * d * d)) * np.exp(-d / .009) * rng.uniform(.05, .3)
        end = min(at + d.size, t.size)
        drops[at:end] += hit[:end - at]
    return close(out + drops * np.exp(-t / .7), .1)


def pop(tone):
    """Unburnt fuel going off in the exhaust."""
    s = .3
    return close(noise(s, band(tone * .7, tone * 9, -.7)) * fall(s, .016, .0006) * 1.5 + modes(s, ((tone, 1.0, .03), (tone * 2.3, .5, .02), (tone * 5.1, .2, .012))))


LOOPS = dict(wind_low=wind_low, wind_high=wind_high, tyre_road=tyre_road, tyre_wet=tyre_wet, tyre_gravel=tyre_gravel, tyre_grass=tyre_grass,
    tyre_slide=tyre_slide, scrape=scrape, rattle=rattle, rain=rain)
ONCE = dict(crash=crash, thud=thud, knock=knock, splash=splash, pop_1=lambda: pop(120), pop_2=lambda: pop(155), pop_3=lambda: pop(98))


# ---------------------------------------------------------------- files

def level(x, loud=.17):
    """The same loudness for all, with room at the top: how loud each one plays is set in the game."""
    x = x * (loud / _rms(x))
    return np.where(np.abs(x) > .6, np.sign(x) * (.6 + .36 * np.tanh((np.abs(x) - .6) / .36)), x)


def start_quiet(x):
    """Turns a loop to start where it is quietest: Ogg is least exact at a file's two ends."""
    power = np.fft.irfft(np.fft.rfft((x.reshape(x.shape[0], -1) ** 2).sum(1)) * np.fft.rfft(np.hanning(RATE // 100), x.shape[0]), x.shape[0])
    return np.roll(x, -(int(np.argmin(power)) - RATE // 200), axis=0)


def save(path, x, quality=5):
    x = x if x.ndim == 2 else x[:, None]
    with tempfile.TemporaryDirectory() as folder:
        raw = os.path.join(folder, "raw.wav")
        with wave.open(raw, "wb") as f:
            f.setnchannels(x.shape[1])
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        os.makedirs(os.path.dirname(path), exist_ok=True)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", raw, "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
            "-c:a", "libvorbis", "-q:a", str(quality), path], check=True)


def main():
    global rng
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", default="", help="names, with commas between")
    parser.add_argument("--out", default=OUT)
    options = parser.parse_args()
    only = options.only.split(",") if options.only else []

    def wanted(name):
        global rng
        rng = np.random.default_rng(zlib.crc32(name.encode()))  # Its own, so changing one sound leaves the others alone.
        return not only or name in only

    for name in ENGINES:
        if not wanted(name):
            continue
        folder = os.path.join(options.out, "engines", name)
        for old in os.listdir(folder) if os.path.isdir(folder) else []:
            if old.endswith((".ogg", ".ogg.import")):
                os.remove(os.path.join(folder, old))
        for word, shares in (("on", ON), ("off", OFF)):
            for share in shares:
                x, rpm = engine(name, share, word == "on")
                save(os.path.join(folder, "%s_%05d.ogg" % (word, round(rpm))), start_quiet(level(x)))
        print("engine", name)
    for name, make in {**LOOPS, **ONCE}.items():
        if not wanted(name):
            continue
        x = make()
        x = start_quiet(level(x, .12)) if name in LOOPS else x / np.abs(x).max() * .85
        save(os.path.join(options.out, "effects", name + ".ogg"), x, 4)
        print("effect", name)


if __name__ == "__main__":
    main()
