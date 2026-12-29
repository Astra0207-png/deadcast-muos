#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <string.h>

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

typedef struct {
    int32_t bindType; /* 0 = NONE, 1 = BUTTON, 2 = AXIS, 3 = HAT */
    union {
        int button;
        int axis;
        struct { int hat; int hat_mask; } hat;
    } value;
} SDL_GameControllerButtonBind_Compat;

#define SDL_JOYBUTTONDOWN 0x603
#define SDL_JOYBUTTONUP   0x604

/* Indices esperados por tu Deadcast Brick.cfg */
#define BRICK_B      0
#define BRICK_A      1
#define BRICK_Y      2
#define BRICK_X      3
#define BRICK_L1     4
#define BRICK_R1     5
#define BRICK_SELECT 6
#define BRICK_START  7
#define BRICK_MENU   8

static int (*real_SDL_PollEvent)(SDL_Event_Compat *) = 0;
static void *(*real_SDL_GameControllerOpen)(int) = 0;
static int (*real_SDL_IsGameController)(int) = 0;
static SDL_GameControllerButtonBind_Compat (*real_SDL_GameControllerGetBindForButton)(void *, int) = 0;

static uint8_t dynamic_map[32];
static int map_initialized = 0;
static int using_dynamic_map = 0;

/* Fallback fijo (el que ya te funciona en Brick Pro con muOS-Keys) */
static uint8_t fallback_map(uint8_t btn) {
    switch (btn) {
        case 6:  return BRICK_A;
        case 5:  return BRICK_B;
        case 7:  return BRICK_X;
        case 8:  return BRICK_Y;
        case 9:  return BRICK_L1;
        case 10: return BRICK_R1;
        case 13: return BRICK_SELECT;
        case 14: return BRICK_START;
        case 15: return BRICK_MENU;
        default: return btn;
    }
}

/* Indices estandar de SDL_GameControllerButton en SDL2 */
enum {
    SDL_CONTROLLER_BUTTON_A = 0,
    SDL_CONTROLLER_BUTTON_B = 1,
    SDL_CONTROLLER_BUTTON_X = 2,
    SDL_CONTROLLER_BUTTON_Y = 3,
    SDL_CONTROLLER_BUTTON_BACK = 4,
    SDL_CONTROLLER_BUTTON_GUIDE = 5,
    SDL_CONTROLLER_BUTTON_START = 6,
    SDL_CONTROLLER_BUTTON_LEFTSHOULDER = 9,
    SDL_CONTROLLER_BUTTON_RIGHTSHOULDER = 10
};

static void init_dynamic_map(int joystick_index) {
    for (int i = 0; i < 32; i++) dynamic_map[i] = (uint8_t)i;

    if (!real_SDL_IsGameController)
        real_SDL_IsGameController = dlsym(RTLD_NEXT, "SDL_IsGameController");
    if (!real_SDL_GameControllerOpen)
        real_SDL_GameControllerOpen = dlsym(RTLD_NEXT, "SDL_GameControllerOpen");
    if (!real_SDL_GameControllerGetBindForButton)
        real_SDL_GameControllerGetBindForButton = dlsym(RTLD_NEXT, "SDL_GameControllerGetBindForButton");

    if (real_SDL_IsGameController && real_SDL_GameControllerOpen &&
        real_SDL_GameControllerGetBindForButton && real_SDL_IsGameController(joystick_index)) {

        void *gc = real_SDL_GameControllerOpen(joystick_index);
        if (gc) {
            struct { int sdl_btn; uint8_t brick_btn; } pairs[] = {
                { SDL_CONTROLLER_BUTTON_A,             BRICK_A },
                { SDL_CONTROLLER_BUTTON_B,             BRICK_B },
                { SDL_CONTROLLER_BUTTON_X,             BRICK_X },
                { SDL_CONTROLLER_BUTTON_Y,             BRICK_Y },
                { SDL_CONTROLLER_BUTTON_LEFTSHOULDER,  BRICK_L1 },
                { SDL_CONTROLLER_BUTTON_RIGHTSHOULDER, BRICK_R1 },
                { SDL_CONTROLLER_BUTTON_BACK,          BRICK_SELECT },
                { SDL_CONTROLLER_BUTTON_START,         BRICK_START },
                { SDL_CONTROLLER_BUTTON_GUIDE,         BRICK_MENU }
            };

            int mapped_count = 0;
            for (int i = 0; i < 9; i++) {
                SDL_GameControllerButtonBind_Compat bind =
                    real_SDL_GameControllerGetBindForButton(gc, pairs[i].sdl_btn);
                if (bind.bindType == 1 && bind.value.button >= 0 && bind.value.button < 32) {
                    dynamic_map[bind.value.button] = pairs[i].brick_btn;
                    mapped_count++;
                }
            }
            if (mapped_count >= 6) {
                using_dynamic_map = 1;
            }
        }
    }
    map_initialized = 1;
}

int SDL_PollEvent(SDL_Event_Compat *event) {
    if (!real_SDL_PollEvent) {
        real_SDL_PollEvent = dlsym(RTLD_NEXT, "SDL_PollEvent");
    }
    int ret = real_SDL_PollEvent(event);
    if (ret && event && (event->type == SDL_JOYBUTTONDOWN || event->type == SDL_JOYBUTTONUP)) {
        if (!map_initialized) {
            init_dynamic_map(event->button.which);
        }
        uint8_t b = event->button.button;
        if (using_dynamic_map && b < 32) {
            event->button.button = dynamic_map[b];
        } else {
            event->button.button = fallback_map(b);
        }
    }
    return ret;
}
