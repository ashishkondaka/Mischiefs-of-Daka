"""Turns the downloaded recordings into the short sounds the game ships in Media/. Needs ffmpeg and numpy.

    python3 -I Tools/sounds.py "<folder with the downloaded packs>"

Reads the three Kenney packs (CC0), lays up to four of their sounds over one another, trims, filters, softens the first knock, and brings every result to the
loudness (A-weighted, loudest 50 ms) of the code-made sound it stands in for. Writes mono 16-bit CAF at 44.1 kHz. What plays when: Engine/Audio/Recordings.swift.
"""
import subprocess, sys
from pathlib import Path
import numpy as np

RATE = 44100
PACKS = {"i": "kenney_impact-sounds", "r": "kenney_rpg-audio", "u": "kenney_interface-sounds"}
# Loudness of the code-made sounds in dB(A), measured from `harness sounds`.
LIKE = {"step": -22.1, "land": -20.6, "hit": -16.9, "rock": -18.1, "glint": -8.4, "gate": -22.6, "equip": -11.0, "tap": -12.2, "denied": -15.6}
# Bright metal and cloth lose their sharpest edge above this many Hz.
CALM = {"equip": 5500, "coins": 6000, "dress": 6000, "glint": 9000, "ui-tap": 6000}


def layers():
    """name -> (like, dB on top, high-pass Hz, softness, seconds, [(pack, file, start s, gain, semitones)])"""
    s = {}
    for n, k in enumerate((0, 1, 3, 6, 7, 8), 1):
        s[f"step-earth-{n}"] = ("step", 0, 90, 1.6, 0.20, [("r", f"footstep0{k}", 0, 1, 0)])
    for k in range(5):
        n = k + 1
        s[f"step-grass-{n}"] = ("step", 0, 110, 3.5, 0.24, [("i", f"footstep_grass_00{k}", 0, 1, 0), ("i", f"footstep_snow_00{k}", 0.004, 0.18, 5)])
        s[f"step-wood-{n}"] = ("step", 0, 90, 1.6, 0.20, [("i", f"footstep_wood_00{k}", 0, 1, 2), ("i", f"impactWood_light_00{k}", 0.002, 0.32, -5)])
        s[f"step-stone-{n}"] = ("step", 0, 130, 2.5, 0.16, [("i", f"footstep_concrete_00{k}", 0, 1, 0), ("r", f"footstep0{(2, 5, 9, 4, 7)[k]}", 0.006, 0.30, 4)])
        s[f"step-snow-{n}"] = ("step", 0, 120, 1.8, 0.30, [("i", f"footstep_snow_00{k}", 0, 1, 2)])
        s[f"hit-{n}"] = ("hit", 0, 80, 1.6, 0.30, [("i", f"impactPunch_medium_00{k}", 0, 0.8, 0), ("i", f"impactWood_medium_00{k}", 0, 0.9, 3), ("r", ("chop", "knifeSlice2", "chop", "knifeSlice2", "chop")[k], 0, 0.22, (0, 2, 3, -2, -3)[k])])
    for k in range(3):
        n = k + 1
        s[f"land-earth-{n}"] = ("land", 0, 70, 1.6, 0.30, [("i", f"impactSoft_medium_00{k}", 0, 0.8, 0), ("r", f"footstep0{(1, 3, 8)[k]}", 0.004, 0.7, -3), ("i", f"footstep_grass_00{k}", 0, 0.4, -4)])
        s[f"land-wood-{n}"] = ("land", 0, 70, 1.5, 0.34, [("i", f"impactPlank_medium_00{(0, 3, 4)[k]}", 0, 1, 0), ("i", f"impactWood_medium_00{k}", 0.012, 0.45, 0)])
        s[f"land-stone-{n}"] = ("land", 0, 80, 1.8, 0.28, [("i", f"impactSoft_medium_00{k}", 0, 0.6, 2), ("i", f"footstep_concrete_00{k}", 0, 0.9, -4), ("r", f"footstep0{(3, 8, 1)[k]}", 0.010, 0.6, 1)])
        s[f"land-snow-{n}"] = ("land", 0, 80, 1.8, 0.40, [("i", f"impactSoft_medium_00{k}", 0, 0.5, 0), ("i", f"footstep_snow_00{k}", 0, 1, -2), ("i", f"footstep_snow_00{k + 2}", 0.05, 0.6, 1)])
        s[f"equip-{n}"] = ("equip", -0.5, 200, 1.5, 0.30, [("r", "metalLatch", 0, 1, (0, -2, 2)[k]), ("r", ("handleSmallLeather", "beltHandle1", "handleSmallLeather2")[k], 0.03, (1.2, 0.5, 1.6)[k], 0)])
        s[f"dress-{n}"] = ("equip", -4, 150, 1.6, 0.60, [("r", ("cloth1", "cloth2", "cloth3")[k], 0, 1, 2), ("r", ("clothBelt2", "beltHandle1", "beltHandle2")[k], 0.12, 0.35, -2)])
    for k in range(4):
        n = k + 1
        s[f"break-rock-{n}"] = ("rock", 0, 60, 1.8, 0.85, [("i", f"impactMining_00{k}", 0, 1, 0), ("i", f"impactPlate_heavy_00{k}", 0.004, 0.45, -5), ("i", f"impactMining_00{(k + 1) % 5}", 0.13, 0.35, 5), ("i", f"impactGeneric_light_00{k}", 0.24, 0.25, -3)])
        s[f"break-wood-{n}"] = ("rock", 0, 70, 1.8, 0.62, [("i", f"impactPlank_medium_00{k}", 0, 1, 0), ("i", f"impactWood_heavy_00{k}", 0, 0.6, 3), ("r", "chop", 0, 0.45, (0, -2, 2, -4)[k]), ("i", f"impactWood_light_00{k}", 0.09, 0.5, -2), ("i", f"impactPlank_medium_00{(k + 2) % 5}", 0.17, 0.35, 5)])
        s[f"glint-{n}"] = ("glint", -3, 900, 1.2, 0.16, [("i", f"impactGlass_light_00{k}", 0, 1, 7)])
    s["coins-1"] = ("glint", -6, 300, 1.4, 0.75, [("r", "handleCoins", 0, 1, 0)])
    s["coins-2"] = ("glint", -6, 300, 1.4, 0.75, [("r", "handleCoins", 0, 1, -2), ("r", "handleCoins2", 0.16, 2.2, 0)])
    s["gate-1"] = ("gate", 3, 60, 1.6, 2.4, [("r", "metalLatch", 0, 0.25, -5), ("r", "doorOpen_2", 0.05, 0.5, -5), ("r", "creak2", 0.75, 0.55, -7), ("i", "impactPlate_heavy_001", 1.94, 1, -3), ("i", "impactMining_000", 1.95, 0.6, -2)])
    s["ui-tap-1"] = ("tap", 0, 200, 1.1, 0.09, [("u", "select_002", 0, 1, 0)])
    s["ui-tap-2"] = ("tap", 0, 200, 1.1, 0.09, [("u", "select_002", 0, 1, 3)])
    s["ui-confirm-1"] = ("tap", -1, 150, 1.1, 0.30, [("u", "confirmation_001", 0, 1, 0)])                                   # G, D, G, D: already in key
    s["ui-back-1"] = ("tap", -1, 150, 1.1, 0.16, [("u", "drop_002", 0, 1, -5.2)])                                         # a soft drop, down to D
    s["ui-back-2"] = ("tap", -1, 150, 1.1, 0.16, [("u", "drop_003", 0, 1, -5.2)])
    s["denied-1"] = ("denied", 0, 100, 1.2, 0.30, [("u", "bong_001", 0, 1, -0.9), ("u", "bong_001", 0.11, 1, -2.9)])        # two knocks, A and G, as before
    return s


def decode(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    x /= np.abs(x).max()
    first = max(int(np.argmax(np.abs(x) > 0.03)) - 40, 0)          # start with the sound: no added delay
    return x[first:]


def bend(x, semitones):
    if not semitones: return x
    step = 2 ** (semitones / 12)
    if step > 1: x = shape(x, lambda f: 1 / np.sqrt(1 + (f / (20000 / step)) ** 16))
    return np.interp(np.arange(0, len(x) - 1, step), np.arange(len(x)), x)


def shape(x, curve):
    n = len(x) + 8192
    return np.fft.irfft(np.fft.rfft(x, n) * curve(np.fft.rfftfreq(n, 1 / RATE)), n)[: len(x)]


def highpass(x, hz):
    """Second order and causal, so nothing rings ahead of the knock."""
    w = 2 * np.pi * hz / RATE; c = np.cos(w); a = np.sin(w) / np.sqrt(2)
    b0, b1, a0, a1, a2 = (1 + c) / 2, -(1 + c), 1 + a, -2 * c, 1 - a
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(len(x) + 8192))
    n = len(x) + 8192
    return np.fft.irfft(np.fft.rfft(x, n) * (b0 + b1 * z + b0 * z * z) / (a0 + a1 * z + a2 * z * z), n)[: len(x)]


def lowpass(x, hz):
    """Two gentle poles, causal."""
    k = 1 - np.exp(-2 * np.pi * hz / RATE); n = len(x) + 8192
    return np.fft.irfft(np.fft.rfft(x, n) * (k / (1 - (1 - k) * np.exp(-2j * np.pi * np.fft.rfftfreq(n)))) ** 2, n)[: len(x)]


def loudness(x):
    def a(f):
        f2 = f * f + 1e-9
        return 12194 ** 2 * f2 ** 2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2)) * 1.2589
    w = int(0.05 * RATE); y = np.concatenate([np.zeros(w), shape(np.concatenate([x, np.zeros(w)]), a)])
    c = np.concatenate([[0], np.cumsum(y * y)])
    return 10 * np.log10((c[w:] - c[:-w]).max() / w + 1e-12)


def limited(x, top=0.88):
    """Bends only what is above two thirds of the ceiling."""
    knee = top * 0.66; over = np.abs(x) > knee; y = x.copy()
    y[over] = np.sign(x[over]) * (knee + (top - knee) * np.tanh((np.abs(x[over]) - knee) / (top - knee)))
    return y


def build(packs, calm, like, extra, hz, soft, seconds, parts):
    mix = np.zeros(int(seconds * RATE))
    for pack, name, at, gain, semitones in parts:
        x = bend(decode(packs / PACKS[pack] / "Audio" / f"{name}.ogg"), semitones) * gain
        i = int(at * RATE); x = x[: max(len(mix) - i, 0)]; mix[i : i + len(x)] += x
    mix = highpass(mix, hz)
    if calm: mix = lowpass(mix, calm)
    mix = np.tanh(mix / np.abs(mix).max() * soft)
    heard = np.nonzero(np.abs(mix) > 0.004 * np.abs(mix).max())[0][-1] + 1
    mix = mix[: heard]; out = min(len(mix) // 3, int(0.045 * RATE)); mix[-out:] *= np.cos(np.linspace(0, np.pi / 2, out)) ** 2
    mix[:22] *= np.linspace(0, 1, 22)                              # half a millisecond
    want = LIKE[like] + extra; gain = 1.0
    for _ in range(12):
        gain = min(gain * 10 ** ((want - loudness(limited(mix * gain))) / 20), 6.0)
    return limited(mix * gain)


def main():
    packs = Path(sys.argv[1]); packs = packs / "downloads" if (packs / "downloads").is_dir() else packs
    media = Path(__file__).resolve().parent.parent / "Media"; media.mkdir(exist_ok=True); total = 0
    sounds = layers()
    for old in media.glob("*.caf"):
        if old.stem not in sounds: old.unlink()
    for name, (like, extra, hz, soft, seconds, parts) in sounds.items():
        x = build(packs, CALM.get(name.rsplit("-", 1)[0]), like, extra, hz, soft, seconds, parts); out = media / f"{name}.caf"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "pcm_s16le", str(out)],
                       input=x.astype(np.float32).tobytes(), check=True)
        total += out.stat().st_size
        print(f"{name:14s} {len(x) / RATE * 1000:5.0f} ms  peak {np.abs(x).max():.2f}  {loudness(x):6.1f} dB(A), wanted {LIKE[like] + extra:6.1f}")
    print(f"{len(sounds)} sounds, {total / 1e6:.2f} MB")


main()
