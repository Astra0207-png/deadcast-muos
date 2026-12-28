# Deadcast for muOS (TrimUI Brick / Brick Pro / tg5040)

One-click `.muxzip` package adapting **Deadcast** (originally built for NextUI on `tg5040`) to run natively on **muOS 2612 Supernova**.

## Note on Source Code
This repository contains the muOS integration files (launch script, core manifest, button mapping, and a lightweight `LD_PRELOAD` input shim) used to wrap the unmodified upstream Deadcast binary for muOS. No modifications were made to Deadcast's upstream C++ source code.

## Features
- Direct framebuffer Vulkan rendering (`libvulkan_malisx2.so`) with automatic virtual geometry management (`fbset`).
- Full support for `muOS-Keys` both in-game (including analog stick mode) and inside Deadcast's internal **Dead UI** menu (`Save/Load States`, `Options`, `Recomp Store`).
- Non-destructive core manifest fusion in user storage (`Sega Dreamcast`).

## Installation
1. Download `Deadcast_muOS.muxzip` from the **Releases** section.
2. Copy `Deadcast_muOS.muxzip` into `ARCHIVE/` on your SD card.
3. Open **Applications -> Archive Manager** on your handheld and install it.
4. Place `dc_boot.bin` and `dc_flash.bin` inside `MUOS/bios/dc/` (or `MUOS/bios/`).
5. Highlight your Dreamcast folder in **Explore**, press **Select -> Assign Core -> Sega -> Sega Dreamcast -> Deadcast (Standalone)**.

## Controls
- **`MENU`**: Opens/closes Deadcast's internal menu.
## Credits & Licenses
- **Deadcast** & **Dead UI System** by `tyrannotorus` (GPL-2.0 / MIT)
- **Flycast** by `flyinghead` (GPL-2.0)
- The muOS launch script and `src/muos_joy_shim.c` are provided under GPL-2.0 / MIT.
