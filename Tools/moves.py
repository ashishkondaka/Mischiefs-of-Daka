#!/usr/bin/env python3
"""Turns the motion of the Universal Animation Library (Quaternius, CC0) into Media/moves.bin.

    python3 -I Tools/moves.py <folder with the downloaded packs> [--list]

Needs numpy. The pack is only read. `--list` prints what every clip of the pack is like and writes nothing.

The file knows nothing about our hero's proportions: Engine/Player/HeroMotion.swift lays it onto his joints when it is read. Little endian:
    header   "MOVE", version, joints, clips (4 x u32), then for every joint where it sits in the rest pose (3 x f32, metres, floor at 0)
    clip     name (16 bytes), frames u32, loops u32, frames per second f32, stance f32, stride f32, hip range f32
    data     clip by clip, frame by frame: how far the hips are from their rest (3 x i16 of the hip range), then the turn of every joint (3 x u16)
Turns are against the parent and against the rest pose, x to his right, y up, z behind him. `stride` is the ground one round of a gait covers and
`stance` the share of it a foot carries weight; both lengths and the hip range are in heights of the hip joint. A gait starts as the right foot lands.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

PACK = "quaternius_universal-animation-library/AnimationLibrary_Godot_Standard"
OUT = Path(__file__).resolve().parent.parent / "Media" / "moves.bin"
FPS, VERSION = 30, 1

# Name in the game, clip of the pack, loops, gait. Only what the game shows: a clip nobody uses is not shipped.
CLIPS = [
    ("idle", "Idle_Loop", True, False),
    ("talk", "Idle_Talking_Loop", True, False),
    ("walk", "Walk_Loop", True, True),
    ("jog", "Jog_Fwd_Loop", True, True),
    ("sprint", "Sprint_Loop", True, True),
    ("land", "Jump_Land", False, False),
    ("interact", "Interact", False, False),
    ("defeat", "Death01", False, False),
]

FINGERS = [f"{f}.0{j}" for f in ("f_index", "f_middle", "f_ring", "f_pinky", "thumb") for j in (1, 2, 3)]
SIDE = ["shoulder", "upper_arm", "forearm", "hand"] + FINGERS + ["thigh", "shin", "foot", "toe"]
# The order of HeroMotion.Bone: the trunk, then his right side, then his left.
JOINTS = ["DEF-" + n for n in ["hips", "spine.001", "spine.002", "spine.003", "neck", "head"] + [f"{n}.{s}" for s in "RL" for n in SIDE]]


def mul(a, b):
    ax, ay, az, aw = np.moveaxis(a, -1, 0)
    bx, by, bz, bw = np.moveaxis(b, -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)


def back(q):
    return q * np.array([-1, -1, -1, 1.0])


def turn(q, v):
    t = 2 * np.cross(q[..., :3], v)
    return v + q[..., 3:] * t + np.cross(q[..., :3], t)


class Pack:
    """The skeleton and the clips of one glTF file with a separate .bin of floats."""

    def __init__(self, stem):
        self.doc = json.loads(Path(f"{stem}.gltf").read_text())
        self.blob = Path(f"{stem}.bin").read_bytes()
        self.nodes = self.doc["nodes"]
        self.parent = [-1] * len(self.nodes)
        for i, n in enumerate(self.nodes):
            for c in n.get("children", []):
                self.parent[c] = i
        self.order, todo = [], list(self.doc["scenes"][0]["nodes"])
        while todo:
            i = todo.pop()
            self.order.append(i)
            todo += self.nodes[i].get("children", [])
        self.index = {n["name"]: i for i, n in enumerate(self.nodes)}
        self.clips = {a["name"]: a for a in self.doc["animations"]}

    def numbers(self, i):
        a = self.doc["accessors"][i]
        v = self.doc["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        if a["componentType"] != 5126 or v.get("byteStride", 4 * n) != 4 * n or a["count"] * n > 10_000_000:
            raise SystemExit("not the kind of file this script reads")
        return np.frombuffer(self.blob, "<f4", a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n).astype(float)

    def length(self, clip):
        return max(self.doc["accessors"][s["input"]]["max"][0] for s in clip["samplers"])

    def curve(self, s, t, loops):
        """Keys at 24 a second, read at any moment through a smooth curve."""
        k, v = self.numbers(s["input"])[:, 0], self.numbers(s["output"]).copy()
        if v.shape[1] == 4:                                               # the short way round from key to key
            for i in range(1, len(v)):
                if v[i] @ v[i - 1] < 0:
                    v[i] = -v[i]
        i = np.clip(np.searchsorted(k, t + 1e-9, side="right") - 1, 0, len(k) - 1)
        if s.get("interpolation") == "STEP" or len(k) < 3:
            r = v[i]
        else:
            i = np.minimum(i, len(k) - 2)
            slope = np.gradient(v, k, axis=0)
            if loops and np.abs(v[0] - v[-1]).max() < 0.02:
                slope[0] = slope[-1] = (v[1] - v[-2]) / (k[1] - k[0] + k[-1] - k[-2])
            h = (k[i + 1] - k[i])[:, None]
            u = np.clip((t - k[i])[:, None] / h, 0, 1)
            r = v[i] * (2 * u**3 - 3 * u**2 + 1) + slope[i] * h * (u**3 - 2 * u**2 + u) + v[i + 1] * (3 * u**2 - 2 * u**3) + slope[i + 1] * h * (u**3 - u**2)
        return r / np.linalg.norm(r, axis=1, keepdims=True) if r.shape[1] == 4 else r

    def pose(self, clip, t, loops=False):
        """Where every joint is and how it is turned, in the file's space, at the moments `t`."""
        at = [np.tile(np.array(n.get("translation", [0, 0, 0]), float), (len(t), 1)) for n in self.nodes]
        way = [np.tile(np.array(n.get("rotation", [0, 0, 0, 1]), float), (len(t), 1)) for n in self.nodes]
        for c in clip["channels"] if clip else []:
            i, path, s = c["target"]["node"], c["target"]["path"], clip["samplers"][c["sampler"]]
            if path == "translation":
                at[i] = self.curve(s, t, loops)
            elif path == "rotation":
                way[i] = self.curve(s, t, loops)
        for i in self.order:
            if (p := self.parent[i]) >= 0:
                at[i], way[i] = at[p] + turn(way[p], at[i]), mul(way[p], way[i])
        # They look along +z with their left at +x; he looks along -z. Half a turn about y brings one onto the other.
        spots = np.stack([at[self.index[j]] for j in JOINTS], 1) * np.array([-1, 1, -1])
        turns = np.stack([way[self.index[j]] for j in JOINTS], 1) * np.array([-1, 1, -1, 1])
        return spots, turns


def carries(spots, side):
    """How low the lower end of a foot is."""
    toe, ankle = (JOINTS.index(f"DEF-{n}.{side}") for n in ("toe", "foot"))
    return np.minimum(spots[:, toe, 1], spots[:, ankle, 1] - 0.085)


def gait(pack, clip, long, leg):
    """When the right foot lands, for which share of the round a foot carries him, and the ground one round covers."""
    t = np.linspace(0, long, 480, endpoint=False)
    spots, _ = pack.pose(clip, t, True)
    down = carries(spots, "R") < 0.028
    toe = spots[:, JOINTS.index("DEF-toe.R"), 2]
    down &= np.roll(toe, -1) - toe > 0                                    # carried back, not merely low on its way forward
    runs, i = [], 0
    while i < len(t):                                                     # the longest stretch, over the seam too
        n = 0
        while n < len(t) and down[(i + n) % len(t)]:
            n += 1
        runs.append((n, i))
        i += max(n, 1)
    n, i = max(runs)
    mid = np.arange(i + n // 5, i + n - n // 5)
    pace = np.median((toe[(mid + 1) % len(t)] - toe[mid % len(t)])) * len(t)
    return t[i % len(t)], n / len(t), pace / leg


def squeeze(q):
    """The three small parts of a turn in 15 bits each; which part was left out goes into the top bits."""
    q = q / np.linalg.norm(q, axis=-1, keepdims=True)
    big = np.abs(q).argmax(-1)
    q = np.where(np.take_along_axis(q, big[..., None], -1) < 0, -q, q)
    rest = np.array([[1, 2, 3], [0, 2, 3], [0, 1, 3], [0, 1, 2]])[big]
    v = np.rint((np.take_along_axis(q, rest, -1) * np.sqrt(2) * 0.5 + 0.5) * 32767).clip(0, 32767).astype(np.uint16)
    v[..., 0] |= ((big & 1) << 15).astype(np.uint16)
    v[..., 1] |= ((big >> 1) << 15).astype(np.uint16)
    return v


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    pack = Pack(Path(sys.argv[1]) / PACK)
    spots, rest = pack.pose(pack.clips["A_TPose"], np.zeros(1))
    spots, rest = spots[0], rest[0]
    leg = spots[JOINTS.index("DEF-thigh.R"), 1]
    above = [JOINTS.index(pack.nodes[pack.parent[pack.index[j]]]["name"]) if j != "DEF-hips" else -1 for j in JOINTS]
    if "--list" in sys.argv:
        for n, c in pack.clips.items():
            g = gait(pack, c, pack.length(c), leg) if "Fwd" in n or "Walk" in n or "Sprint" in n else None
            print(f"{n:24} {pack.length(c):.3f} s", f"lands at {g[0]:.3f}, stance {g[1]:.3f}, {g[2]:.3f} hip heights a round" if g else "")
        return
    heads, body = b"", b""
    for name, source, loops, walks in CLIPS:
        clip = pack.clips[source]
        first, last = 0.0, pack.length(clip)
        stance = stride = 0.0
        if walks:
            first, stance, stride = gait(pack, clip, last, leg)
            t = np.arange(n := round(last * FPS)) / n * last
            t, rate = (t + first) % last, n / last
        else:
            n = round(last * FPS) + (0 if loops else 1)
            steps = n if loops else n - 1
            t, rate = np.arange(n) / steps * last, steps / last
        at, way = pack.pose(clip, t, loops)
        moved = mul(way, back(rest)[None])                                # from the rest pose, in the world
        own = np.stack([moved[:, j] if above[j] < 0 else mul(back(moved[:, above[j]]), moved[:, j]) for j in range(len(JOINTS))], 1)
        hips = (at[:, 0] - spots[0]) / leg
        reach = max(np.abs(hips).max(), 1e-3)
        heads += struct.pack("<16sIIffff", name.encode(), n, int(loops), rate, stance, stride, reach)
        packed = np.rint(hips / reach * 32767).astype("<i2")
        turns = squeeze(own).astype("<u2")
        body += b"".join(packed[f].tobytes() + turns[f].tobytes() for f in range(n))
        print(f"{name:10} {source:20} {n:4} frames at {rate:.2f}" + (f", stance {stance:.3f}, {stride:.3f} hip heights a round, made for {stride * leg / last:.2f} m/s on legs of {leg:.2f} m" if walks else ""))
    OUT.write_bytes(b"MOVE" + struct.pack("<III", VERSION, len(JOINTS), len(CLIPS)) + spots.astype("<f4").tobytes() + heads + body)
    print(OUT, OUT.stat().st_size, "bytes")


main()
