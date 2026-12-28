"""Cuts a loop without a click out of a recording of an engine, bike or car, for game/sound/engines/.

Needs Python 3 with numpy, and ffmpeg, which reads nearly every kind of sound file. From the project folder:

    python3 tools/sounds/cut_loop.py bike.wav --engine=superbike --rpm=9500 --at=12.5
    python3 tools/sounds/cut_loop.py car.mp3 --cylinders=4 --at=3

Pick a place (--at, in seconds) where the engine holds its revs for a second or two. --rpm is how fast it turns there. If you
don't know, give the number of --cylinders instead: it then saves nothing, but lists what the tone of the engine could mean; the one
that fits what you hear is the --rpm for the next time. --off is for the throttle shut. The file goes in the engine's folder, named by the revs; take the
made-up ones (make_sounds.py) out of that folder once there are a few real ones, so that the two are not mixed.
How a car is made to sound like a bike is set in the engine's .tres file: pitch, grunt and bass.
Only use recordings whose licence allows use in a game, and credit them in ARR_OWN in game/ui/about_menu.gd.
"""
import argparse
import os
import subprocess

import numpy as np

import make_sounds as ms

RATE = ms.RATE


def read(path):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(raw, "<f4").astype(float)


def tones(x):
    """How often a second the sound repeats itself, the likeliest first: the bangs, or once round all cylinders."""
    f = np.fft.rfftfreq(2 * x.size, 1.0 / RATE)
    power = np.abs(np.fft.rfft(x - x.mean(), 2 * x.size)) ** 2 * (f < 1500) * (f > 25)
    like = np.fft.irfft(power)[:x.size // 2]
    like = like / like[0] / (1 - np.arange(like.size) / x.size)
    lags = np.arange(1, min(RATE // 12, like.size - 1))
    tops = [k for k in lags if like[k] > like[k - 1] and like[k] >= like[k + 1] and k > RATE // 1100]
    return [(RATE / k, like[k]) for k in sorted(tops, key=lambda k: -like[k])[:12]]


def cut(x, start, seconds, blend=.08):
    """The best place to end near start + seconds, where the sound is as it was at the start; the two are blended there."""
    n = int(blend * RATE)
    first = int(start * RATE)
    head = x[first:first + n]
    low, high = int((start + seconds * .75) * RATE), min(int((start + seconds * 1.25) * RATE), x.size - n)
    if high <= low:
        raise SystemExit("The recording is too short for that: give an earlier --at or fewer --seconds.")
    look = x[low:high + n]
    size = 1 << int(np.ceil(np.log2(look.size + n)))
    match = np.fft.irfft(np.fft.rfft(look, size) * np.conj(np.fft.rfft(head, size)), size)[:high - low]
    power = np.convolve(look ** 2, np.ones(n), "valid")[:high - low]
    score = match / np.sqrt(power * (head ** 2).sum() + 1e-12)
    best = int(np.argmax(score))
    end = low + best
    out = x[first:end].copy()
    fade = np.linspace(0, 1, n)
    out[:n] = x[end:end + n] * (1 - fade) + out[:n] * fade
    return out, score[best]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("recording")
    parser.add_argument("--engine", default="", help="the folder in game/sound/engines")
    parser.add_argument("--at", type=float, default=0.0)
    parser.add_argument("--seconds", type=float, default=1.7)
    parser.add_argument("--rpm", type=float, default=0.0)
    parser.add_argument("--cylinders", type=int, default=0)
    parser.add_argument("--off", action="store_true")
    parser.add_argument("--out", default=ms.OUT)
    options = parser.parse_args()
    x = read(options.recording)
    loop, fit = cut(x, options.at, options.seconds)
    if options.rpm <= 0 or not options.engine:
        if options.cylinders <= 0:
            raise SystemExit("Give --engine and --rpm, or --cylinders to see what the revs could be.")
        found = {}
        likely = tones(loop)
        for hertz, sure in likely:
            if sure < .9 * likely[0][1]:
                continue
            for each in (options.cylinders, 1):
                rpm = hertz * 120.0 / each
                if 700 < rpm < 20000 and not any(abs(rpm / other - 1) < .04 for other in found):
                    found[rpm] = sure
        for rpm in sorted(found):
            print("%6.0f revs a minute, %.0f%%" % (rpm, 100 * found[rpm]))
        return
    rpm = options.rpm
    path = os.path.join(options.out, "engines", options.engine, "%s_%05d.ogg" % ("off" if options.off else "on", round(rpm)))
    ms.save(path, ms.start_quiet(ms.level(loop)))
    print("%s, %.2f s, the ends %.0f%% alike%s" % (os.path.normpath(path), loop.size / RATE, 100 * fit, "" if fit > .6 else ": you may hear the join, try another --at"))


if __name__ == "__main__":
    main()
