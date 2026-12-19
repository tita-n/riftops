#!/usr/bin/env python3
"""Generate original RIFT OPS audio and launcher icons using only the stdlib.

No downloaded art, samples, fonts, or network access are required. Re-run from the
repository root with: python3 tools/generate_assets.py
"""
from __future__ import annotations

import math
import random
import struct
import wave
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
AUDIO = ROOT / "assets" / "audio"
ICONS = ROOT / "assets" / "icons"
RATE = 22050


def write_wav(name: str, samples: list[float]) -> None:
    AUDIO.mkdir(parents=True, exist_ok=True)
    pcm = bytearray()
    for sample in samples:
        value = int(max(-1.0, min(1.0, sample)) * 32767)
        pcm.extend(struct.pack("<h", value))
    with wave.open(str(AUDIO / name), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(RATE)
        output.writeframes(pcm)


def tone(duration: float, frequency: float, decay: float = 8.0, volume: float = 0.5) -> list[float]:
    return [
        volume * math.sin(2 * math.pi * frequency * i / RATE) * math.exp(-decay * i / RATE)
        for i in range(int(duration * RATE))
    ]


def mix_into(target: list[float], source: list[float], offset: float = 0.0, gain: float = 1.0) -> None:
    start = int(offset * RATE)
    needed = start + len(source)
    target.extend([0.0] * max(0, needed - len(target)))
    for index, sample in enumerate(source):
        target[start + index] += sample * gain


def generate_audio() -> None:
    random.seed(4757)
    duration = 0.19
    shot = []
    phase = 0.0
    for i in range(int(duration * RATE)):
        t = i / RATE
        phase += 2 * math.pi * (150 - 520 * t) / RATE
        envelope = math.exp(-24 * t)
        noise = random.uniform(-1, 1) * 0.42
        body = math.sin(phase) * 0.55 + (1 if math.sin(phase * 0.51) > 0 else -1) * 0.12
        shot.append((noise + body) * envelope * 0.72)
    write_wav("rifle.wav", shot)
    write_wav("hit.wav", tone(0.11, 1450, 32, 0.42))
    write_wav("empty.wav", tone(0.055, 180, 55, 0.32))
    write_wav("ui.wav", tone(0.075, 660, 35, 0.24))

    kill: list[float] = []
    mix_into(kill, tone(0.18, 520, 15, 0.32))
    mix_into(kill, tone(0.24, 780, 12, 0.30), 0.10)
    write_wav("kill.wav", kill)

    reload_samples: list[float] = []
    for offset, frequency in [(0.0, 240), (0.12, 170), (0.23, 420)]:
        click = [random.uniform(-1, 1) * math.exp(-65 * i / RATE) * 0.35 for i in range(int(0.05 * RATE))]
        mix_into(reload_samples, click, offset)
        mix_into(reload_samples, tone(0.06, frequency, 45, 0.18), offset)
    write_wav("reload.wav", reload_samples)

    respawn = []
    for i in range(int(0.48 * RATE)):
        t = i / RATE
        frequency = 260 + 620 * t
        envelope = math.sin(math.pi * min(1.0, t / 0.48)) ** 2
        respawn.append(0.25 * math.sin(2 * math.pi * frequency * t) * envelope)
    write_wav("respawn.wav", respawn)
    write_wav("countdown.wav", tone(0.16, 440, 18, 0.28))


def png_chunk(kind: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)


def write_png(path: Path, pixels: list[list[tuple[int, int, int, int]]]) -> None:
    height = len(pixels)
    width = len(pixels[0])
    raw = b"".join(b"\x00" + b"".join(bytes(pixel) for pixel in row) for row in pixels)
    data = b"\x89PNG\r\n\x1a\n"
    data += png_chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    data += png_chunk(b"IDAT", zlib.compress(raw, 9))
    data += png_chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


def inside_polygon(x: float, y: float, polygon: list[tuple[float, float]]) -> bool:
    inside = False
    previous = polygon[-1]
    for current in polygon:
        x1, y1 = previous
        x2, y2 = current
        if (y1 > y) != (y2 > y):
            crossing = (x2 - x1) * (y - y1) / (y2 - y1) + x1
            if x < crossing:
                inside = not inside
        previous = current
    return inside


def generate_icon(path: Path, size: int, background: bool, safe_scale: float = 1.0) -> None:
    # Four-times supersampling gives clean edges without an image dependency.
    scale = 4
    n = size * scale
    polygons = [
        ([(0.14, 0.76), (0.47, 0.15), (0.63, 0.15), (0.38, 0.76)], (32, 227, 212, 255)),
        ([(0.45, 0.88), (0.79, 0.25), (0.91, 0.25), (0.59, 0.88)], (255, 91, 85, 255)),
        ([(0.23, 0.66), (0.63, 0.66), (0.57, 0.77), (0.17, 0.77)], (217, 251, 255, 255)),
    ]
    rows: list[list[tuple[int, int, int, int]]] = []
    for y in range(n):
        row = []
        for x in range(n):
            nx = (x + 0.5) / n
            ny = (y + 0.5) / n
            cx = 0.5 + (nx - 0.5) / safe_scale
            cy = 0.5 + (ny - 0.5) / safe_scale
            color = (7, 16, 31, 255) if background else (0, 0, 0, 0)
            for polygon, paint in polygons:
                if inside_polygon(cx, cy, polygon):
                    color = paint
            row.append(color)
        rows.append(row)
    # Box-filter the supersampled canvas.
    output = []
    for y in range(size):
        row = []
        for x in range(size):
            values = [rows[y * scale + dy][x * scale + dx] for dy in range(scale) for dx in range(scale)]
            row.append(tuple(sum(pixel[channel] for pixel in values) // len(values) for channel in range(4)))
        output.append(row)
    write_png(path, output)


def generate_icons() -> None:
    generate_icon(ICONS / "main_192x192.png", 192, True)
    generate_icon(ICONS / "adaptive_foreground_432x432.png", 432, False, 0.72)
    generate_icon(ICONS / "adaptive_background_432x432.png", 432, True)


if __name__ == "__main__":
    generate_audio()
    generate_icons()
    print(f"Generated original assets in {AUDIO.relative_to(ROOT)} and {ICONS.relative_to(ROOT)}")
