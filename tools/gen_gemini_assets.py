"""
Gemini API Asset Generator (2D Concept Art + Audio/TTS/SFX)
Reads GEMINI_API_KEY from d:\Games\game-2d\.env (or environment variable).

Usage:
  python tools/gen_gemini_assets.py --image linh_thach
  python tools/gen_gemini_assets.py --image all
  python tools/gen_gemini_assets.py --tts "Vạn Kiếm Quy Tông!" --out Assets/audio/voice_van_kiem.wav
  python tools/gen_gemini_assets.py --sfx all
"""

import argparse
import base64
import math
import os
import random
import struct
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONCEPT_DIR = ROOT / "tools" / "concept_2d"
AUDIO_DIR = ROOT / "Assets" / "audio" / "generated"

ITEM_PROMPTS = {
    "linh_thach": (
        "3D game asset concept art of a glowing Xianxia Spirit Stone (Linh Thach), "
        "cluster of translucent cyan-blue hexagonal magic crystals with subtle golden runes "
        "on a small dark stone base, 3/4 isometric view, clean solid dark gray background, "
        "stylized fantasy game prop, crisp lighting, no text, no watermark"
    ),
    "dan_duoc": (
        "3D game asset concept art of a glowing Xianxia Cultivation Elixir Pill (Linh Dan), "
        "luminous golden-jade spherical alchemy pill with swirling golden aura veins, "
        "3/4 isometric view, clean solid dark gray background, stylized fantasy game prop, "
        "crisp lighting, no text, no watermark"
    ),
    "binh_dan_duoc": (
        "3D game asset concept art of a Xianxia Jade Elixir Bottle (Binh Ngoc Dan Duoc), "
        "celadon jade gourd-shaped porcelain bottle with ornate gold collar, red silk tassel, "
        "and glowing cork, 3/4 isometric view, clean solid dark gray background, "
        "stylized fantasy game prop, crisp lighting, no text, no watermark"
    ),
    "khoang_thach": (
        "3D game asset concept art of a Xianxia Spirit Ore (Khoang Thach), "
        "jagged dark obsidian rock chunk with glowing violet and gold crystal veins, "
        "3/4 isometric view, clean solid dark gray background, stylized fantasy game prop, "
        "crisp lighting, no text, no watermark"
    ),
    "thao_duoc": (
        "3D game asset concept art of a Xianxia Spirit Herb (Linh Thao), "
        "luminous emerald-jade medicinal lotus plant with glowing golden petals and dewdrops, "
        "3/4 isometric view, clean solid dark gray background, stylized fantasy game prop, "
        "crisp lighting, no text, no watermark"
    ),
    "ruong_bau": (
        "3D game asset concept art of a Xianxia Treasure Chest (Ruong Bau), "
        "ornate dark red lacquered wooden chest with gilded bronze corners and a glowing jade lock, "
        "3/4 isometric view, clean solid dark gray background, stylized fantasy game prop, "
        "crisp lighting, no text, no watermark"
    ),
}


def load_env_key() -> str:
    key = os.environ.get("GEMINI_API_KEY", "").strip()
    if key:
        return key
    env_path = ROOT / ".env"
    if env_path.exists():
        for line in env_path.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line.startswith("GEMINI_API_KEY="):
                return line.split("=", 1)[1].strip().strip('"').strip("'")
    return ""


def get_client():
    api_key = load_env_key()
    if not api_key:
        raise RuntimeError("GEMINI_API_KEY not found in .env or environment.")
    from google import genai
    return genai.Client(api_key=api_key)


def generate_image(item_id: str, custom_prompt: str = "", model: str = "gemini-3.1-flash-lite-image"):
    CONCEPT_DIR.mkdir(parents=True, exist_ok=True)
    prompt = custom_prompt or ITEM_PROMPTS.get(item_id)
    if not prompt:
        raise ValueError(f"Unknown item_id '{item_id}'. Available: {list(ITEM_PROMPTS.keys())}")

    client = get_client()
    from google.genai import types

    print(f"[Gemini Image] Generating '{item_id}' with {model}...")
    resp = client.models.generate_content(
        model=model,
        contents=prompt,
        config=types.GenerateContentConfig(
            response_modalities=["IMAGE"],
        ),
    )

    out_path = CONCEPT_DIR / f"{item_id}.png"
    for cand in resp.candidates or []:
        for part in cand.content.parts or []:
            if getattr(part, "inline_data", None) and part.inline_data.data:
                data = part.inline_data.data
                if isinstance(data, str):
                    data = base64.b64decode(data)
                out_path.write_bytes(data)
                print(f"[OK] Saved 2D concept -> {out_path}")
                return out_path
    raise RuntimeError(f"No image returned by Gemini API for '{item_id}'.")


def generate_tts(text: str, out_path: Path, voice: str = "Kore", model: str = "gemini-3.8-flash-tts"):
    out_path.parent.mkdir(parents=True, exist_ok=True)
    client = get_client()
    from google.genai import types

    print(f"[Gemini TTS] Generating voice -> {out_path}...")
    resp = client.models.generate_content(
        model=model,
        contents=text,
        config=types.GenerateContentConfig(
            response_modalities=["AUDIO"],
            speech_config=types.SpeechConfig(
                voice_config=types.VoiceConfig(
                    prebuilt_voice_config=types.PrebuiltVoiceConfig(voice_name=voice)
                )
            ),
        ),
    )
    for cand in resp.candidates or []:
        for part in cand.content.parts or []:
            if getattr(part, "inline_data", None) and part.inline_data.data:
                pcm = part.inline_data.data
                if isinstance(pcm, str):
                    pcm = base64.b64decode(pcm)
                with wave.open(str(out_path), "wb") as wf:
                    wf.setnchannels(1)
                    wf.setsampwidth(2)
                    wf.setframerate(24000)
                    wf.writeframes(pcm)
                print(f"[OK] Saved TTS audio -> {out_path}")
                return out_path
    raise RuntimeError("No audio returned by Gemini TTS.")


def _write_wav(path: Path, samples: list[float], sr: int = 24000):
    path.parent.mkdir(parents=True, exist_ok=True)
    peak = max((abs(s) for s in samples), default=1.0) or 1.0
    scale = 0.88 / peak
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        frames = bytearray()
        for s in samples:
            val = max(-1.0, min(1.0, s * scale))
            frames.extend(struct.pack("<h", int(val * 32767)))
        wf.writeframes(bytes(frames))


def generate_procedural_sfx(sfx_name: str):
    """Zero-cost local procedural skill SFX (.wav) for crisp combat feedback."""
    sr = 24000
    rng = random.Random(42)

    if sfx_name == "sword_slash":
        dur = 0.42
        n = int(sr * dur)
        samples = []
        for i in range(n):
            t = i / sr
            env = math.exp(-t * 9.0) * min(1.0, t * 40.0)
            freq = 1400.0 * math.exp(-t * 6.5) + 220.0
            noise = (rng.random() * 2.0 - 1.0) * 0.45
            tone = math.sin(2.0 * math.pi * freq * t) * 0.55 + math.sin(2.0 * math.pi * freq * 2.1 * t) * 0.25
            samples.append((tone + noise) * env)
    elif sfx_name == "thunder_strike":
        dur = 0.75
        n = int(sr * dur)
        samples = []
        for i in range(n):
            t = i / sr
            crack = math.exp(-t * 18.0) * (rng.random() * 2.0 - 1.0) * 1.2
            rumble = math.exp(-t * 3.8) * math.sin(2.0 * math.pi * (85.0 - 30.0 * t) * t) * 0.7
            zap = math.exp(-t * 11.0) * math.sin(2.0 * math.pi * (900.0 + 400.0 * math.sin(t * 90.0)) * t) * 0.35
            samples.append(crack + rumble + zap)
    elif sfx_name == "fire_burst":
        dur = 0.65
        n = int(sr * dur)
        samples = []
        lp = 0.0
        for i in range(n):
            t = i / sr
            env = math.exp(-t * 4.5) * min(1.0, t * 25.0)
            raw = rng.random() * 2.0 - 1.0
            lp = lp * 0.82 + raw * 0.18
            boom = math.sin(2.0 * math.pi * (120.0 * math.exp(-t * 3.0) + 45.0) * t) * 0.65
            samples.append((lp * 1.4 + boom) * env)
    elif sfx_name == "ice_shatter":
        dur = 0.55
        n = int(sr * dur)
        samples = []
        freqs = [1760.0, 2349.0, 3136.0, 4186.0]
        for i in range(n):
            t = i / sr
            env = math.exp(-t * 7.5) * min(1.0, t * 60.0)
            chime = sum(math.sin(2.0 * math.pi * f * t) for f in freqs) * 0.22
            crisp = (rng.random() * 2.0 - 1.0) * math.exp(-t * 22.0) * 0.5
            samples.append((chime + crisp) * env)
    elif sfx_name == "pickup_item":
        dur = 0.35
        n = int(sr * dur)
        samples = []
        for i in range(n):
            t = i / sr
            env = math.exp(-t * 9.0) * min(1.0, t * 50.0)
            f = 880.0 if t < 0.12 else 1318.5
            samples.append((math.sin(2.0 * math.pi * f * t) + 0.3 * math.sin(4.0 * math.pi * f * t)) * env)
    else:
        raise ValueError(f"Unknown sfx '{sfx_name}'")

    out = AUDIO_DIR / f"sfx_{sfx_name}.wav"
    _write_wav(out, samples, sr)
    print(f"[OK] Saved SFX -> {out}")
    return out


def main():
    parser = argparse.ArgumentParser(description="Gemini API + Procedural Asset Generator")
    parser.add_argument("--image", help="Item ID (or 'all') to generate 2D concept art via Gemini API")
    parser.add_argument("--prompt", default="", help="Custom prompt override for --image")
    parser.add_argument("--model", default="gemini-3.1-flash-lite-image", help="Gemini image model")
    parser.add_argument("--tts", help="Text to synthesize via Gemini TTS")
    parser.add_argument("--out", default="", help="Output path for --tts")
    parser.add_argument("--sfx", help="Procedural skill SFX name (or 'all')")
    args = parser.parse_args()

    if args.image:
        targets = list(ITEM_PROMPTS.keys()) if args.image == "all" else [args.image]
        for item_id in targets:
            generate_image(item_id, args.prompt, args.model)

    if args.tts:
        out_path = Path(args.out) if args.out else AUDIO_DIR / "tts_output.wav"
        generate_tts(args.tts, out_path)

    if args.sfx:
        all_sfx = ["sword_slash", "thunder_strike", "fire_burst", "ice_shatter", "pickup_item"]
        targets = all_sfx if args.sfx == "all" else [args.sfx]
        for name in targets:
            generate_procedural_sfx(name)


if __name__ == "__main__":
    main()
