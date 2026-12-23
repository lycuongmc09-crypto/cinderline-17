# CREDITS — CINDERLINE 17

## Overview

CINDERLINE 17 is a LÖVE 11.5 project. This file documents asset provenance for
content actually present in this repository. Generated assets can be rebuilt
with the scripts listed at the end; no external asset is credited here unless
it is present on disk.

## 3D models

Low-poly models under `assets/models/` originate from **Kenney** game asset
packs, released under **CC0 1.0 Universal**. Pack folders present in the
project:

- `blaster-kit`
- `city-kit-commercial`
- `city-kit-industrial`
- `city-kit-roads`
- `factory-kit`
- `mini-characters`
- `modular-space-kit`
- `space-station-kit`
- `survival-kit`

Models were converted locally (axis conversion, manifest generation) by the
project build tooling; no model geometry was traced from commercial games.

## Sound effects

Selected sound effects under `assets/audio/sfx/` originate from **Kenney**
audio packs, released under **CC0 1.0 Universal**, including packs downloaded
locally such as impact / interface / UI / digital / RPG / sci-fi sound packs
and a fighter voiceover pack (the `fighter_*.ogg` files in `assets/audio/sfx/`).

These SFX are distinct from the radio voice lines in `assets/audio/voice/`
(see below).

## Base PBR-style textures

Base surface photographs under `assets/textures/` (asphalt, brick, concrete,
concrete_dark, concrete_stain, corrugated steel, metal plate, paving stones,
rust, tiles) originate from **ambientCG**, released under **CC0 1.0**.
Source packs used locally included Asphalt012, Bricks075A, Concrete027,
Concrete034, Concrete042A, CorrugatedSteel005, MetalPlates006, PavingStones070,
Rust004 and Tiles101 (1K JPG). Files were resized/renamed locally for the game.

## Fonts

Fonts under `assets/fonts/` are distributed under the **SIL Open Font
License 1.1 (OFL)** via Google Fonts:

- Barlow Condensed (Regular / Medium / SemiBold / Bold)
- Be Vietnam Pro (Regular / Medium / SemiBold / Bold) — Vietnamese UI text
- Oswald (variable weight)
- Share Tech Mono (Regular)
- JetBrains Mono (variable weight)
- Rajdhani SemiBold

## Engine libraries

- **LÖVE 11.5** — game runtime (engine dependency of the project).
- **g3d** — 3D library bundled under `g3d/` (MIT License, upstream project).

## Radio voice lines (synthetic)

Voice lines in `assets/audio/voice/` (`intro_*`, `ch1_*` … `ch4_*`,
`warden_*`, `end`, `death_1`, `pickup_clamp`, `low_health`,
`checkpoint`) are **synthetic and generated locally** — there are no human
voice actors for these lines.

- TTS engine: Microsoft Windows **System.Speech (SAPI)** desktop synthesizer,
  generated on the development machine into `.work-until/raw-voice/`.
- "Nightjar" lines: **Microsoft Zira Desktop** voice.
- "Warden" lines: **Microsoft David Desktop** voice, slower rate / lower
  pitch via SSML prosody, plus extra lowpass and distortion in post-processing.
- English text was synthesized; Vietnamese is used for in-game subtitles/UI,
  not for the English desktop voices.
- Post-processing (radio filter, saturation, static bed, crackle, fade and
  loudness normalization, OGG Vorbis encoding) was done locally with
  `tools/gen_audio_assets.py` (Python/NumPy) and ffmpeg.
- Reproduce the raw synthesis with `tools/gen_voice.ps1` (Windows/PowerShell).

## Procedural music and ambience

All tracks in `assets/audio/music/` (title, zone1–zone4, boss, ending, death)
and `assets/audio/amb/` (rain, wind, canal, foundry, fire, static) are
**original procedural synthesis** generated locally with
`tools/gen_audio_assets.py` (NumPy waveform synthesis, FFT filtering and
convolution-style reverb, ffmpeg OGG encoding). No commercial recordings,
samples or MIDI files of existing game soundtracks are used. The music is an
original score inspired by the game's mood, not a cover or arrangement of any
existing soundtrack.

## Custom posters, signs, emblems and UI art

The following are original procedural art generated locally with
`tools/gen_custom_textures.py` (Python/PIL), using only the OFL fonts above
and code-drawn shapes, gradients, grunge overlays and glow effects:

- Directorate / resistance posters (`poster_silence_*.jpg`,
  `poster_resist_*.jpg`)
- Neon/industrial signs (`sign_q*.png`, `sign_danger.png`,
  `sign_directorate.png`, `sign_17.png`)
- Directorate eye emblem and Relay emblem (`emblem_*.png`)
- Star field (`sky_stars.png`)
- UI sprites (`assets/ui/`: glow, spark, rain streak, crosshairs, logo,
  vignette, grain, scanline, bar background)

Slogans and emblems are original designs created for this fictional
"Directorate of Silence" / "Relay Nine" setting.

## Rebuilding generated assets

```powershell
powershell -ExecutionPolicy Bypass -File tools/gen_voice.ps1   # raw SAPI wavs (Windows)
python tools/gen_audio_assets.py voice                          # radio-processed voice OGGs
python tools/gen_audio_assets.py music                          # music OGGs
python tools/gen_audio_assets.py amb                            # ambience OGG loops
python tools/gen_custom_textures.py                             # posters/signs/emblems/UI
```

## What is NOT claimed

No assets from commercial games (including Half-Life 2 textures, models,
music or voice recordings) are included or credited. Any resemblance is in
theme/mood only; all CINDERLINE 17-specific art, voice, music and ambience
in the owned asset folders above was generated locally as described.
