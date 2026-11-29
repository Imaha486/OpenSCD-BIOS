# OpenSCD BIOS

A from-scratch, compatible replacement for the PC Engine **Super System Card (Ver. 3.00)**
CD-ROM BIOS, for use in emulators. Prototype stage.

- Version: **v0.11** (2026-11-29; v0.9 was the first public release)
- Author: Imaha486
- License: zlib (see `LICENSE.txt`)
- Repository: https://github.com/Imaha486/OpenSCD-BIOS
- ROM image: `openscd.pce` (262,144 bytes, no header), SHA-1 `d1e0dae12a5c1fcf45177721898b906e27260ad9`

**The full documentation is in Japanese: [README_ja.md](README_ja.md)** (usage, test results,
implementation status, how it was made, build). Version history: [CHANGELOG_ja.md](CHANGELOG_ja.md).

## What it is

OpenSCD BIOS is written in HuC6280 assembly (ca65). It contains no code or data copied from
the original System Card. The original ROM was never disassembled; it was only used as a
black box: the same test discs were run on both ROMs and the observable results (API return
values, bus access sequences, sound register output) were compared.

Some small tables ended up with the same values as the original because they were measured
or computed from the documented hardware behaviour (note periods, envelope shapes, simple
waveforms). The built-in PSG waveforms are a lossy re-synthesis of what the original writes
to the sound chip, not an independent design. This is described openly in the section
"作り方について" of `README_ja.md`; please read it if this matters for your use.

The built-in fonts are generated from the public-domain Shinonome font (see `FONT_NOTICE.txt`),
so glyph shapes differ from the original card.

## Usage

Select `openscd.pce` in your emulator where the System Card (CD-ROM BIOS) image is expected.

- A title screen appears; press RUN to boot the CD.
- Hold RUN and press SELECT for a soft reset (same condition as the original).
- Ootake: put the file next to `Ootake.exe` as `SYSCARD.pce`.
- Emulators that expect a fixed file name: rename it (for example `syscard3.pce`).

## Status

Checked on MAME, a Mednafen-based core (beetle-pce-fast) and Ootake 3.06 / 3.07 (under Wine).
Six commercial titles were checked, **only their opening parts, and without listening to the
sound**:

| Title | Result |
|---|---|
| Rainbow Islands | boots to the title screen |
| Magicoal | opening demo, title, start of the action part |
| Götzendiener | title screen, start of the game |
| Metamor Jupiter | opening, title screen |
| Doukyuusei | opening, title, start of the game |
| Dragon Slayer: The Legend of Heroes | opening, first conversation, map |

Implemented: boot/IPL, interrupt handling, CD_* (read, play, search, sub-Q, ...), AD_*
(ADPCM, including streaming playback), BM_* (backup RAM, original format), EX_* (video,
pad, fonts, ...), MA_* (math), PSG driver.
Not implemented: GRP_BIOS (graphics driver), the built-in CD player and backup RAM manager
screens. Compatibility with titles other than the six above is unknown.

## Build

Needs cc65 (ca65/ld65) and Python 3.

```
./build.sh        ->  build/openscd.pce
```

The build is deterministic. `build.sh` prints the SHA-1 and reports whether the result is
identical to the released `openscd.pce`.

## Disclaimer

This is a hobby project. It is not affiliated with or endorsed by NEC, NEC Home Electronics,
Hudson Soft, Konami or any other rights holder. "PC Engine", "SUPER CD-ROM²" and
"Super System Card" are trademarks of their respective owners and are used here only to
say what this software is compatible with. No original System Card ROM and no commercial
software is included. The software is provided as is, without warranty.

## Reporting problems

Please open an issue at https://github.com/Imaha486/OpenSCD-BIOS/issues with: emulator name and version, OpenSCD BIOS version (shown on the
title screen), the title and the scene, what happens and what the original System Card
does there. **Do not attach original ROMs or disc images.**
