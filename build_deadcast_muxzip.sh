#!/usr/bin/env bash
set -euo pipefail

PAK_SRC="$HOME/Descargas/DC-DEADCAST.pak"
SHIM_SRC="$HOME/deadcast_shim/muos_joy_shim.c"
SHIM_SO="$HOME/deadcast_shim/libdeadcast_muos_joy.so"
BUILD_DIR="$HOME/deadcast_muxzip_build"
OUT_ZIP="$HOME/Descargas/Deadcast_muOS.muxzip"

rm -rf "$BUILD_DIR" "$OUT_ZIP"
mkdir -p "$BUILD_DIR/script/launch"
mkdir -p "$BUILD_DIR/emulator/deadcast/bios"
mkdir -p "$BUILD_DIR/info/manifest/core/Sega"

# Copiar binarios, librerias y licencias
cp -r "$PAK_SRC/deadcast" "$PAK_SRC/lib" "$PAK_SRC/config" "$PAK_SRC/mappings" "$PAK_SRC/licenses" "$BUILD_DIR/emulator/deadcast/"
cp "$SHIM_SO" "$BUILD_DIR/emulator/deadcast/lib/"
cp "$SHIM_SRC" "$BUILD_DIR/emulator/deadcast/licenses/muos_joy_shim.c"
chmod +x "$BUILD_DIR/emulator/deadcast/deadcast" "$BUILD_DIR/emulator/deadcast/lib/libdeadcast_muos_joy.so"

cat << 'CRED_EOF' > "$BUILD_DIR/emulator/deadcast/licenses/CREDITS-muOS.txt"
Deadcast for muOS (TrimUI Brick / Brick Pro / tg5040)

Credits & Licenses:
- Deadcast by tyrannotorus (https://github.com) - GPL-2.0
- Flycast by flyinghead (https://github.com) - GPL-2.0
- Dead UI System by tyrannotorus (https://github.com) - MIT
- muOS launch script & input shim (licenses/muos_joy_shim.c) - GPL-2.0 / MIT
CRED_EOF

cat << 'README_EOF' > "$BUILD_DIR/emulator/deadcast/README-muOS.txt"
Deadcast (Standalone) for muOS 2612 Supernova (TrimUI Brick / Brick Pro / tg5040)

About this release:
This package adapts the unmodified upstream Deadcast binary (originally built for NextUI on tg5040) to run natively under muOS Supernova via a custom launch script, a fused core manifest, and a lightweight LD_PRELOAD input shim (licenses/muos_joy_shim.c). No changes were made to Deadcast's upstream C++ source code.

Installation:
1. Copy Deadcast_muOS.muxzip into /ARCHIVE on your SD card.
2. Open Applications -> Archive Manager on your handheld and install Deadcast_muOS.muxzip.
3. Place dc_boot.bin and dc_flash.bin inside /MUOS/bios/dc/ (or /MUOS/bios/).
4. In Explore, highlight your Dreamcast folder -> Select -> Assign Core -> Sega -> Sega Dreamcast -> Deadcast (Standalone).

Controls:
- MENU: Opens/closes Deadcast's internal menu (A: Confirm, B: Back).
- SELECT: Toggles D-Pad between Dreamcast D-Pad and Analog Stick.

Credits & Licenses:
- Deadcast & Dead UI System by tyrannotorus (GPL-2.0 / MIT)
- Flycast by flyinghead (GPL-2.0)
- Full license texts and the muOS input shim source (muos_joy_shim.c) are included in emulator/deadcast/licenses/.
README_EOF

# Mapeo alineado con el shim de muOS-Keys
cat << 'MAP_EOF' > "$BUILD_DIR/emulator/deadcast/mappings/SDL_muOS-Keys.cfg"
[analog]
bind0 = 0-:btn_analog_left
bind1 = 0+:btn_analog_right
bind2 = 1-:btn_analog_up
bind3 = 1+:btn_analog_down

[digital]
bind0 = 1:btn_a
bind1 = 0:btn_b
bind2 = 3:btn_x
bind3 = 2:btn_y
bind4 = 4:btn_trigger_left
bind5 = 5:btn_trigger_right
bind6 = 7:btn_start
bind7 = 256:btn_dpad1_up
bind8 = 257:btn_dpad1_down
bind9 = 258:btn_dpad1_left
bind10 = 259:btn_dpad1_right
bind11 = 6:btn_dpad_stick

[emulator]
dead_zone = 10
mapping_name = Deadcast Brick
rumble_power = 100
saturation = 100
triggers = 2,5
version = 3
MAP_EOF

# Lanzador de muOS
cat << 'LAUNCH_EOF' > "$BUILD_DIR/script/launch/ext-deadcast.sh"
#!/bin/sh

. /opt/muos/script/var/display.sh

NAME=$1
CORE=$2
FILE=${3%/}

(
	LOG_INFO "$0" 0 "Content Launch" "DETAIL"
	LOG_INFO "$0" 0 "NAME" "$NAME"
	LOG_INFO "$0" 0 "CORE" "$CORE"
	LOG_INFO "$0" 0 "FILE" "$FILE"
) &

READ_VAR HOME "device" "board/home"
export HOME

SETUP_SDL_ENVIRONMENT

EMUDIR="$MUOS_SHARE_DIR/emulator/deadcast"
SAVEDIR="$MUOS_STORE_DIR/save/deadcast"
BIOSDIR="$MUOS_STORE_DIR/bios"

mkdir -p "$SAVEDIR/mappings" "$EMUDIR/bios" "$BIOSDIR/dc"
cp -f "$EMUDIR/mappings/SDL_muOS-Keys.cfg" "$SAVEDIR/mappings/SDL_muOS-Keys.cfg"

export PLATFORM="tg5040"
export DEADCAST_HOME="$SAVEDIR"
export HOME="$DEADCAST_HOME"
export DEADCAST_BIOS_PATH="$EMUDIR/bios:$BIOSDIR/dc:$BIOSDIR"
export LD_LIBRARY_PATH="$EMUDIR/lib:${LD_LIBRARY_PATH:-}"

if [ -f "$SDL_GAMECONTROLLERCONFIG_FILE" ]; then
	GC_LINE="$(grep 'muOS-Keys' "$SDL_GAMECONTROLLERCONFIG_FILE" | head -n 1 | sed 's/,$//')"
	[ -n "$GC_LINE" ] && export SDL_GAMECONTROLLERCONFIG="$GC_LINE"
fi

# Resolver primer disco si es una playlist .m3u
case "$FILE" in
*.m3u | *.M3U)
	DISC="$(tr -d '\r' <"$FILE" | grep -v '^[[:space:]]*$' | grep -v '^#' | head -n 1)"
	case "$DISC" in
	/*) ;;
	*) DISC="$(dirname "$FILE")/$DISC" ;;
	esac
	;;
*)
	DISC="$FILE"
	;;
esac

if [ ! -f "$DISC" ]; then
	LOG_ERROR "$0" 0 "Deadcast" "No disc found at $DISC"
	exit 1
fi

if [ ! -f "$DEADCAST_HOME/emu.cfg" ]; then
	cp "$EMUDIR/config/emu.cfg" "$DEADCAST_HOME/emu.cfg"
fi

export DEADCAST_ROM="$FILE"
SET_VAR "system" "foreground_process" "deadcast"

# Ajustar framebuffer virtual a 16384 lineas para Vulkan
ORIG_FB="$(fbset 2>/dev/null | sed -n 's/^[[:space:]]*geometry //p')"
fbset -g 1024 768 1024 16384 32 2>/dev/null || true

# Silenciar mensajes de consola para evitar tirones
CONSOLE_LEVEL="$(cut -f1 /proc/sys/kernel/printk 2>/dev/null)"
echo 1 >/proc/sys/kernel/printk 2>/dev/null || true

cleanup() {
	[ -n "$ORIG_FB" ] && fbset -g $ORIG_FB 2>/dev/null || fbset -g 1024 768 1024 2304 32 2>/dev/null || true
	[ -n "$CONSOLE_LEVEL" ] && echo "$CONSOLE_LEVEL" >/proc/sys/kernel/printk 2>/dev/null || true
	sync
}
trap cleanup EXIT INT TERM HUP QUIT

cd "$EMUDIR" || exit 1

# Bucle para soportar reinicio al cambiar de nucleo (exit 86)
while :; do
	LD_PRELOAD="$EMUDIR/lib/libdeadcast_muos_joy.so" ./deadcast "$DISC"
	code=$?
	[ "$code" = 86 ] || break
done
LAUNCH_EOF

chmod +x "$BUILD_DIR/script/launch/ext-deadcast.sh"

# Manifiesto de nucleos para Sega Dreamcast
cat << 'JSON_EOF' > "$BUILD_DIR/info/manifest/core/Sega/Sega Dreamcast.json"
{
  "catalogue": "Sega Dreamcast",
  "lookup": 0,
  "default": "deadcast",
  "friendly": [
    "segadreamcast",
    "segadc",
    "sdc",
    "redream",
    "flycast",
    "dreamcast",
    "dc",
    "deadcast"
  ],
  "bios": [
    {
      "file": "dc/dc_boot.bin",
      "hash": "e10c53c2f8b90bab96ead2d368858623"
    },
    {
      "file": "dc/dc_flash.bin",
      "hash": "0a93f7940c455905bea6e392dfde92a4"
    }
  ],
  "libretro": {
    "flycast": {
      "name": "Flycast",
      "core": "flycast_libretro.so",
      "config": "Flycast"
    },
    "morpheuscast xtreme": {
      "name": "MorpheusCast Xtreme",
      "core": "km_morpheuscast_xtreme_libretro.so",
      "config": "MorpheusCast Xtreme",
      "bios_required": 0
    }
  },
  "external": {
    "deadcast": {
      "name": "Deadcast (Standalone)",
      "core": "ext-deadcast",
      "launcher": "deadcast.sh"
    },
    "flycast": {
      "name": "Flycast (Standalone)",
      "core": "ext-flycast",
      "launcher": "flycast.sh"
    }
  },
  "runtime": "external"
}
JSON_EOF

cd "$BUILD_DIR"
zip -r -9 "$OUT_ZIP" script emulator info
ls -lh "$OUT_ZIP"
