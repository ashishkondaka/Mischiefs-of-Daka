#!/usr/bin/env python3
"""Turns the photographed materials (ambientCG, CC0) into Media/photographs.astc.

    python3 -I Tools/textures.py <folder with the downloaded packs> [preview folder]

Needs numpy and Pillow; the ASTC encoder is the one macOS ships (libate). The packs are only read.

The file holds what Engine/Render/PhotoTextures.swift hands to the GPU: a 32 byte header (magic, version, size, layers, levels,
bytes per texel block), then for the tint and after it the detail picture: layer by layer, level by level, ASTC 4x4 blocks.
The channels mean what they mean in Materials.msl:
    tint     rgb = colour factor / 2, a = height
    detail   rg = slope / 4 + 0.5 (along u, along v with v running down the picture), b = roughness offset + 0.5, a = openness
"""
import ctypes, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

SIZE, LEVELS = 1024, 9                      # the smallest level is 4 x 4, one block
OUT = Path(__file__).resolve().parent.parent / "Media" / "photographs.astc"

# One entry per layer, in the order of `PhotoTextures.Layer`. `mean` and `slope` are what the painted picture has, so paint and light stay in balance.
LAYERS = [
    dict(name="Bark014_2K-JPG", mean=(0.875, 0.860, 0.835), spread=0.250, colour=0.28, slope=0.70, flatten=0.75, moss=None, rough=0.03, shade=0.80),
    dict(name="PavingStones036_2K-JPG", mean=(1.010, 1.000, 0.965), spread=0.180, colour=0.30, slope=0.42, flatten=0.85, moss=(0.84, 1.06, 0.62), rough=0.05, shade=0.85),
]


def read(folder, name, kind):
    im = Image.open(folder / name / f"{name}_{kind}.jpg")
    a = np.asarray(im, np.float64)
    a = a / (65535.0 if a.max() > 255 else 255.0)
    return a if a.ndim == 3 else a[..., None]


def halve(a):
    return (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]) / 4


def paint(a, brush):
    """A median per channel: photographed grain goes, edges stay, which sits better beside painted pictures (and packs better)."""
    r = brush // 2
    b = np.pad(a, ((r, r), (r, r), (0, 0)), mode="wrap")
    out = [np.asarray(Image.fromarray((b[..., c] * 65535).astype(np.int32).astype(np.float32)).filter(ImageFilter.MedianFilter(brush))) for c in range(a.shape[2])]
    return np.stack(out, -1)[r:-r, r:-r].astype(np.float64) / 65535


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def luma(c):
    return c @ np.array([0.2126, 0.7152, 0.0722])


def soften(a, sigma):
    """Gaussian that wraps round, because the pictures tile. `sigma` in texels."""
    n = a.shape[0]
    f = np.fft.fftfreq(n)
    g = np.exp(-2 * (np.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a, axes=(0, 1)) * (g if a.ndim == 2 else g[..., None]), axes=(0, 1)))


def step(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def convert(folder, k):
    colour = paint(halve(linear(read(folder, k["name"], "Color")[..., :3])), 5)
    normal = soften(halve(read(folder, k["name"], "NormalGL")[..., :3]), 0.8) * 2 - 1
    rough = halve(read(folder, k["name"], "Roughness"))[..., 0]
    height = halve(read(folder, k["name"], "Displacement"))[..., 0]
    hidden = halve(read(folder, k["name"], "AmbientOcclusion"))[..., 0]

    # Colour: evened out over large distances, calmed down, with the hue pulled towards grey.
    y = luma(colour)
    hue = colour / np.maximum(y, 1e-4)[..., None]
    if k["moss"]:
        green = step(0.06, 0.30, (colour[..., 1] - np.maximum(colour[..., 0], colour[..., 2])) / np.maximum(colour.max(-1), 1e-4))
        green = np.clip(soften(green, 1.0), 0, 1)
        y = y * (1 - 0.15 * green)
    y = y / soften(y, SIZE / 9) ** k["flatten"]
    y = y / y.mean()
    y = 1 + np.tanh((y - 1) / 0.55) * 0.55                       # lichen dots and black cracks lose their edge
    y = 1 + (y - y.mean()) * (k["spread"] / y.std())
    bare = (1 - green)[..., None] if k["moss"] else np.ones_like(y)[..., None]
    hue = 1 + np.tanh((hue / ((hue * bare).sum((0, 1)) / bare.sum()) - 1) * 1.5) / 1.5 * k["colour"]
    if k["moss"]:
        hue = hue * (1 - 0.85 * green)[..., None] + np.array(k["moss"]) * (0.85 * green)[..., None]
    tint = np.clip(y, 0.3, 1.7)[..., None] * hue * np.array(k["mean"])
    tint = np.clip(tint * (luma(np.array(k["mean"])) / luma(tint).mean()), 0, 2)

    # Slope: a normal n lies on a height field with dh/dx = -n.x / n.z; the picture's green axis points up, ours runs down.
    z = np.maximum(normal[..., 2], 0.25)
    slope = np.stack([-normal[..., 0] / z, normal[..., 1] / z], -1)
    slope -= slope.mean((0, 1))
    check(slope, height)
    slope *= k["slope"] / np.sqrt((slope ** 2).mean())
    slope = 1.9 * np.tanh(slope / 1.9)

    lo, hi = np.percentile(height, [1, 99])
    height = np.clip((height - lo) / (hi - lo), 0, 1)
    offset = np.clip((rough - rough.mean()) * 0.5, -0.2, 0.2) + k["rough"]
    open_ = 1 - (1 - np.clip(hidden / np.percentile(hidden, 98), 0, 1)) * k["shade"]
    return np.concatenate([tint / 2, height[..., None]], -1), np.concatenate([slope / 4 + 0.5, offset[..., None] + 0.5, open_[..., None]], -1)


def check(slope, height):
    """The slopes must point the way the height map says they do."""
    h = soften(height, 2)
    down = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    right = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    u = np.corrcoef(soften(slope[..., 0], 2).ravel(), right.ravel())[0, 1]
    v = np.corrcoef(soften(slope[..., 1], 2).ravel(), down.ravel())[0, 1]
    print(f"  slope against height map: u {u:+.2f}, v {v:+.2f}")
    if min(u, v) < 0.2:
        sys.exit("The normal map does not match the height map: wrong direction?")


# MARK: ASTC

class Size(ctypes.Structure):
    _fields_ = [("x", ctypes.c_uint32), ("y", ctypes.c_uint32), ("z", ctypes.c_uint32)]


class Texels(ctypes.Structure):
    _fields_ = [("texels", ctypes.c_void_p), ("size", Size), ("row", ctypes.c_size_t), ("slice", ctypes.c_size_t)]


class Blocks(ctypes.Structure):
    _fields_ = [("blocks", ctypes.c_void_p), ("row", ctypes.c_size_t), ("slice", ctypes.c_size_t)]


ate = ctypes.CDLL("/usr/lib/libate.dylib")
ate.at_encoder_create.restype = ctypes.c_void_p
ate.at_encoder_create.argtypes = [ctypes.c_ulong, ctypes.c_uint32, ctypes.c_ulong, ctypes.c_uint32, ctypes.c_void_p]
ate.at_encoder_compress_texels.restype = ctypes.c_float
ate.at_encoder_compress_texels.argtypes = [ctypes.c_void_p, ctypes.POINTER(Texels), ctypes.POINTER(Blocks), ctypes.c_float, ctypes.c_uint64]
ate.at_encoder_decompress_texels.restype = ctypes.c_int
ate.at_encoder_decompress_texels.argtypes = [ctypes.c_void_p, ctypes.POINTER(Blocks), ctypes.POINTER(Texels), ctypes.c_uint64]
RGBA8, STRAIGHT, ASTC4, EQUAL = 5, 0, 1, 1 << 6
encoder = ate.at_encoder_create(RGBA8, STRAIGHT, ASTC4, STRAIGHT, None)


def compress(a):
    """One level to ASTC, and how far each channel is from what went in (dB)."""
    n = a.shape[0]
    src = np.ascontiguousarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8))
    raw = ctypes.create_string_buffer(n * n + 16)
    at = (ctypes.addressof(raw) + 15) & ~15
    texels, blocks = Texels(src.ctypes.data, Size(n, n, 1), n * 4, n * n * 4), Blocks(at, n * 4, n * n)
    if ate.at_encoder_compress_texels(encoder, texels, blocks, 0.0, EQUAL) < 0:
        sys.exit("ASTC encoder failed")
    back = np.zeros_like(src)
    if ate.at_encoder_decompress_texels(encoder, blocks, Texels(back.ctypes.data, Size(n, n, 1), n * 4, n * n * 4), 0) != 0:
        sys.exit("ASTC decoder failed")
    error = ((src.astype(float) - back) ** 2).mean((0, 1))
    return ctypes.string_at(at, n * n), 10 * np.log10(255 ** 2 / np.maximum(error, 1e-9))


def main():
    folder = Path(sys.argv[1])
    parts = {"tint": [], "detail": []}
    for k in LAYERS:
        print(k["name"])
        for name, picture in zip(("tint", "detail"), convert(folder, k)):
            level = picture
            if len(sys.argv) > 2:
                Image.fromarray((level[..., :3] * 255).astype(np.uint8)).save(Path(sys.argv[2]) / f"{k['name']}-{name}.png")
            print(f"  {name}: mean", (level.mean((0, 1)) * (2 if name == "tint" else 1)).round(3), "spread", (level.std((0, 1)) * (2 if name == "tint" else 1)).round(3))
            for m in range(LEVELS):
                data, quality = compress(level)
                parts[name].append(data)
                if m in (0, 2):
                    print(f"  {name} level {m}: {quality.round(1)} dB")
                level = halve(level)
    data = struct.pack("<8s6I", b"PHOTOTEX", 1, SIZE, len(LAYERS), LEVELS, 16, 0) + b"".join(parts["tint"] + parts["detail"])
    OUT.parent.mkdir(exist_ok=True)
    OUT.write_bytes(data)
    print(f"{OUT.name}: {len(data) / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
