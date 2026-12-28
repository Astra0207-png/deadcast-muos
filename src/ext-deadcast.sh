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
