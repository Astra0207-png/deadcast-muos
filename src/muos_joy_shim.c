#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>

typedef union {
    uint32_t type;
    struct {
        uint32_t type;
        uint32_t timestamp;
        int32_t which;
        uint8_t button;
        uint8_t state;
        uint8_t padding1;
        uint8_t padding2;
    } button;
    uint8_t padding[64];
} SDL_Event_Compat;

#define SDL_JOYBUTTONDOWN 0x603
#define SDL_JOYBUTTONUP   0x604

/* Traduce los indices de muOS-Keys a los indices de NextUI (tg5040) */
static uint8_t map_muos_to_brickpad(uint8_t btn) {
    switch (btn) {
        case 6:  return 1; /* A */
        case 5:  return 0; /* B */
        case 7:  return 3; /* X */
        case 8:  return 2; /* Y */
        case 9:  return 4; /* L1 */
        case 10: return 5; /* R1 */
        case 13: return 6; /* Select */
        case 14: return 7; /* Start */
        case 15: return 8; /* Menu */
        default: return btn;
    }
}

static int (*real_SDL_PollEvent)(SDL_Event_Compat *) = 0;

int SDL_PollEvent(SDL_Event_Compat *event) {
    if (!real_SDL_PollEvent) {
        real_SDL_PollEvent = dlsym(RTLD_NEXT, "SDL_PollEvent");
    }
    int ret = real_SDL_PollEvent(event);
    if (ret && event && (event->type == SDL_JOYBUTTONDOWN || event->type == SDL_JOYBUTTONUP)) {
        event->button.button = map_muos_to_brickpad(event->button.button);
    }
    return ret;
}
