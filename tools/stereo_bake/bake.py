"""Prépare les bruitages stéréo à partir des gestes sonores de l'arcade.

Depuis la racine importée, avec Python 3, numpy, scipy et Godot dans le PATH
ou GODOT_BIN défini, lancer python3 tools/stereo_bake/bake.py.
Aucun traitement de signal ni outil Python n'est nécessaire dans le jeu.
"""

import os
import subprocess
import tempfile
from pathlib import Path
from zlib import crc32

import numpy as np
from scipy import signal
from scipy.io import wavfile
from scipy.ndimage import uniform_filter1d

HERE = Path(__file__).resolve().parent
SR = 24_000
TAU = np.pi * 2


def rms(x):
    return np.sqrt(np.mean(x*x))


def level(x, target):
    return x * (target / max(1e-10, rms(x)))


def smooth(x):
    u = np.clip(x, 0, 1)
    return u*u*(3 - 2*u)


def band(x, lo, hi, loop=False):
    sections = signal.butter(2, (lo, hi), btype="bandpass", fs=SR, output="sos")
    if loop:
        return signal.sosfilt(sections, np.tile(x, 2))[len(x):]
    return signal.sosfilt(sections, x)


def lag(x, ms, loop=False):
    frames = round(ms * SR / 1000)
    y = np.roll(x, frames)
    if not loop:
        y[:frames] = 0
    return y


def gestures(kind, u):
    """Le geste avance avec l'énergie audible, y compris sur les sons très brefs."""
    if kind in ("left", "right"):
        return (1 if kind == "right" else -1) * np.tanh((u - .5) * 4)
    if kind == "steps":
        return np.tanh(2 * np.sin(TAU * (2.1*u - .16)))
    if kind == "bounce":
        return -np.cos(TAU * 1.4*u)
    if kind == "fan":
        return np.sin(TAU * 1.35*u) * (.36 + .64*u)
    if kind == "inward":
        return np.cos(TAU * 1.7*u) * (1 - smooth((u-.35)/.65))
    if kind == "drift":
        return np.sin(TAU * (u - .19))
    if kind == "circle":
        return np.sin(TAU * u)
    if kind == "coil":
        return np.sin(TAU * (1.5*u + 1.5*u*u))
    raise ValueError(kind)


# Modes de résonance des matériaux. Le troisième coefficient est la durée
# d'amortissement, indépendante de la durée du son synthétisé par le jeu.
MODES = {
    "wood": ((1, 1, .049), (2.79, .52, .023), (4.72, .24, .017)),
    "metal": ((1, 1, .057), (2.31, .48, .080), (4.27, .33, .036)),
    "thud": ((1, 1, .069), (1.53, .42, .036), (3.85, .12, .023)),
    "rubber": ((1, 1, .045), (1.92, .21, .033), (3.12, .1, .012)),
    "crash": ((1, 1, .12), (1.71, .66, .067), (4.29, .19, .053)),
    "glass": ((1, 1, .056), (2.01, .23, .046), (3.68, .15, .023)),
    "ice": ((1, 1, .085), (1.501, .68, .054), (3.33, .28, .031)),
}


def texture(t, source, env, family, f, rng):
    """Corps et détails d'attaque pour les sources non bouclées."""
    noise = rng.normal(size=t.size)
    length = t.size / SR
    u = t / length
    if family in MODES:
        curve = .012 if family == "rubber" else .002 if family in ("ice", "glass", "metal") else .006
        out = np.zeros_like(t)
        offsets = [0.]
        if family in ("crash", "ice"):
            offsets.extend([.044, .093, .16, .238, .344])
        elif family in ("wood", "metal"):
            offsets.append(min(.071, length * .31))
        for index, start in enumerate(offsets):
            if start >= length:
                break
            a = np.maximum(0, t-start)
            shape = smooth(a / .0023) * (.57 ** index)
            base = f if not index else f * rng.uniform(.72, 1.88)
            phase = TAU * base * (a + curve * (1 - np.exp(-a/.013)))
            for ratio, strength, decay in MODES[family]:
                out += strength * np.sin(phase*ratio) * shape * np.exp(-a/decay)
        grit = band(noise, 550, 5250) * np.exp(-t/.016)
        if family == "crash":
            grit += 1.5 * band(noise, 135, 1250) * np.exp(-t/.134)
        return out + (.08 if family in ("ice", "glass") else .26) * grit
    if family in ("bell", "prism"):
        # Chaque attaque du motif d'origine excite une lame. D'abord le bois,
        # puis un harmonique plus fragile qui s'efface avant l'attaque suivante.
        out = np.zeros_like(t)
        for k in range(round((length-.22)/.075)+1):
            start = round(k*.075*SR)
            span = min(1152, len(t)-start)
            spec = np.abs(np.fft.rfft(source[start:start+span]*np.hanning(span), n=8192))
            pitch = f if k == 0 else np.argmax(spec)*SR/8192
            a = np.maximum(0., t-.075*k)
            phase = TAU * pitch * (a + .00019*(1 - np.exp(-a/.005)))
            out += smooth(a/.004) * (np.exp(-a/.053)*np.sin(phase)
                                    + .26*np.exp(-a/.025)*np.sin(phase*2.013))
            if family == "prism":
                out += .23 * smooth(a/.017)*np.exp(-a/.071)*np.sin(phase*1.501)
        return out
    if family == "voice":
        return env * (np.sin(TAU*f*(t-.11*t*u)) + .29*np.sin(TAU*f*2.09*t)
                      + .096*band(noise, 920, 4200))
    if family == "magnet":
        phase = TAU*(t*f + .42*np.sin(14*t))
        field = np.sin(phase)*np.sin(TAU*(3*t + .72*t*t))**4
        return (.36 + .64*env) * (field + .32*np.sin(phase*1.501)*np.sin(t*7)**4)
    if family == "slide":
        return env * (band(noise, 470, 4360) + .43*np.sin(TAU*f*t*(1-.38*u)+.7*np.sin(t*95)))
    if family == "rotor":
        ripple = (.5 + .5*np.cos(TAU*f*t*.072))**2
        return env*(.51+.49*ripple)*(np.sin(TAU*f*t*(.91+.1*u)) + .44*band(noise, 140, 1800))
    if family == "jet":
        breath = band(noise, max(50, .64*f), min(3400, 5*f))
        return env**.68 * (breath*1.66 + .29*np.sin(TAU*f*t*(.65+.54*u)))
    if family == "wing":
        beat = (.5 + .5*np.cos(TAU*4.8*t))**1.5
        return env**.65 * (.27+.73*beat) * (band(noise, 380, 2740) + .29*np.sin(TAU*f*t*(1-.32*u)))
    if family == "lift":
        return env * (np.sin(TAU*f*t*(.53+u)) + .27*np.sin(TAU*f*t*(.91+1.9*u)))
    if family == "orbit":
        return env**.63 * (np.sin(TAU*f*t+.98*np.sin(20*t)) + .45*np.sin(TAU*f*1.51*t+1.5*np.sin(13*t)))
    raise ValueError(family)


def render(key, x, family, pitch, width, motion=None):
    rng = np.random.default_rng(crc32(key.encode()))
    t = np.arange(len(x))/SR
    u = np.arange(len(x))/len(x)
    loop = family == "hum"
    env = np.sqrt(np.maximum(0, uniform_filter1d(x*x, SR//50, mode="wrap" if loop else "constant")))
    env /= max(1.e-10, env.max())
    # Assise au centre, harmoniques et petits reflets latéraux au-dessus.
    top = 4180 if family in ("voice", "slide", "rotor") else 6850
    core = band(x, 33, top, loop)
    body = .73*core + .27*band(core, 74, 2050, loop)
    if loop:
        layer = np.sin(TAU*pitch*t + .74*np.sin(TAU*3*u)) * (.6+.4*np.cos(TAU*5*u))
    else:
        layer = texture(t, x, env, family, pitch, rng)
    amount = {"voice":.22, "hum":.21, "rotor":.27, "slide":.34, "bell":.64,
              "prism":.69, "magnet":.31, "wing":.45, "ice":.57, "rubber":.61}.get(family, .48)
    dry = body + level(layer, amount*rms(body))
    diffuse = band(dry, 235, 6050, loop)
    # Trois retours non synchrones, avec un espacement propre à chaque objet.
    times = rng.uniform([2.4, 8.3, 18.1], [6.9, 15.6, 27.8])
    a, b, c = (lag(diffuse, dt, loop) for dt in times)
    mid = dry + .090*a + .062*b + .032*c
    side = a - .78*b + .39*c
    if motion:
        progress = u if loop else np.cumsum(env**.75)/np.sum(env**.75)
        pan = gestures(motion, progress)
        if not loop:
            # L'attaque ne doit pas attirer tout le mixage d'un côté.
            pan -= np.average(pan, weights=diffuse**2)
        side = level(side, .53) + level(pan*diffuse, .95)
    else:
        side += .28 * band(layer, 300, 4250, loop) * rms(diffuse)/max(rms(layer), 1e-9)
    # Écarter du signal central la composante corrélée pour équilibrer L/R.
    side -= mid * (np.sum(mid*side)/np.sum(mid**2))
    side = level(side, rms(mid)*width/100)
    output = np.column_stack((mid+side, mid-side))
    if not loop:
        output *= (smooth(t/.0018)*smooth(t[::-1]/.012))[:, None]
    # Même énergie par canal pour comparer à niveau proche. Les moteurs et
    # les sons agressifs laissent un peu plus de place aux autres effets.
    trim = -2.0 if family in ("slide", "rotor", "crash", "voice") else -.8
    output = level(output, rms(x) * 10**(trim/20))
    if loop:
        # Choisir la coupe périodique la plus proche du repos sur les deux canaux.
        curvature = np.roll(output, 1, axis=0) + np.roll(output, -1, axis=0) - 2*output
        cost = np.max(np.abs(output), axis=1) + 600*np.max(np.abs(curvature), axis=1)
        output = np.roll(output, -int(np.argmin(cost)), axis=0)
    peak = np.max(np.abs(output))
    return output * min(1., .86/peak)


def presets():
    for line in (HERE/"presets.txt").read_text(encoding="utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            key, family, pitch, width, *motion = line.split()
            yield key, (family, float(pitch), float(width), *motion)


def process(folder):
    recipes = dict(presets())
    files = {f.stem for f in folder.glob("*.wav")}
    if files != recipes.keys():
        raise ValueError("Recettes à synchroniser", files ^ recipes.keys())
    for key, params in recipes.items():
        rate, samples = wavfile.read(folder/f"{key}.wav")
        assert rate == SR and samples.ndim == 1
        chip = samples.dtype == np.uint8
        scale = 128 if chip else 32768
        x = samples.astype(float)/scale - int(chip)
        stereo = render(key, x, *params)
        if not np.isfinite(stereo).all() or rms(stereo[:, 0]-stereo[:, 1]) < 1e-5:
            raise ValueError(f"Stéréo invalide pour {key}")
        pcm = np.rint(stereo*scale).astype("i1" if chip else "<i2")
        pcm.tofile(folder/f"{key}.pcm")


def godot(action, folder):
    cmd = [os.getenv("GODOT_BIN", "godot"), "--headless", "--script",
           "res://tools/stereo_bake/bake.gd", "--", action, str(folder)]
    subprocess.run(cmd, check=True, cwd=HERE.parents[1])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as work:
        godot("source", work)
        process(Path(work))
        godot("pack", work)
