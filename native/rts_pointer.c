// Optional Windows VISE plugin. Only polls mouse movement during an active RTS
// session in the foreground. No window hooks, cursor warps or input remapping.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include <GameInput.h> // Microsoft.GameInput native/include/v0
#include <vise.h>

#define VIEW(s) ((vise_str_view_t){(s), sizeof(s)-1})
static vise_handle_t listener, ticker;
static vise_host_api_v1 host;
static HMODULE library;
static IGameInput *input;
static ULONGLONG deadline, last_tick;
static bool tracking, reported;
static int64_t last_x, last_y, last_wheel;

static bool connect_mouse(void) {
    library = LoadLibraryExW(L"GameInput.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (!library) return false;
    typedef HRESULT (WINAPI *CreateInput)(IGameInput **);
    CreateInput create = (CreateInput)(void *)GetProcAddress(library, "GameInputCreate");
    return create && SUCCEEDED(create(&input)) && input;
}

static void disconnect_mouse(void) {
    if (input) input->lpVtbl->Release(input);
    if (library) FreeLibrary(library);
    library = NULL;
    input = NULL;
}

static bool position(int64_t *x, int64_t *y, int64_t *wheel) {
    IGameInputReading *reading = NULL;
    if (!input || FAILED(input->lpVtbl->GetCurrentReading(input, GameInputKindMouse, NULL, &reading))
            || !reading) return false;
    GameInputMouseState mouse = {0};
    const bool ok = reading->lpVtbl->GetMouseState(reading, &mouse);
    reading->lpVtbl->Release(reading);
    if (ok) {
        *x = mouse.positionX;
        *y = mouse.positionY;
        *wheel = mouse.wheelY;
    }
    return ok;
}

// A short lease prevents polling if the Luau instance disappears unexpectedly.
static void VISE_CALL enable(void *user, vise_str_view_t name, vise_str_view_t payload) {
    (void)user; (void)name;
    const bool on = payload.len == 4 && !memcmp(payload.data, "true", 4);
    ULONGLONG now = GetTickCount64();
    if (!on || now >= deadline) {
        tracking = false;
        reported = false;
    }
    deadline = on ? now + 1800 : 0;
}

static void publish(const vise_host_api_v1 *api, ULONGLONG now, int64_t x, int64_t y, int64_t wheel) {
    const bool fresh = !tracking || now - last_tick > 300;
    int64_t dx = fresh ? 0 : x - last_x;
    int64_t dy = fresh ? 0 : y - last_y;
    int64_t dw = fresh ? 0 : wheel - last_wheel;
    tracking = true;
    last_tick = now;
    last_x = x;
    last_y = y;
    last_wheel = wheel;
    if (dw < -12000 || dw > 12000) dw = 0;
    if (reported && !dx && !dy && !dw) return;
    if (dx < -8192 || dx > 8192 || dy < -8192 || dy > 8192) return;
    char json[80];
    int size = snprintf(json, sizeof json, "{\"dx\":%d,\"dy\":%d,\"wheel\":%d}", (int)dx, (int)dy, (int)dw);
    if (size <= 0 || (size_t)size >= sizeof json) return;
    vise_str_view_t payload = {json, (size_t)size};
    if (api->emit_event(api->ctx, VIEW("rts03.pointer.delta"), payload, VISE_EVENT_EMIT_EXCLUDE_SELF) == VISE_OK)
        reported = true;
}

static void VISE_CALL poll_mouse(void *user, double dt) {
    (void)user; (void)dt;
    const ULONGLONG now = GetTickCount64();
    if (now >= deadline) {
        tracking = false;
        return;
    }
    DWORD pid = 0;
    GetWindowThreadProcessId(GetForegroundWindow(), &pid);
    int32_t menu = 0;
    int64_t x, y, wheel;
    if (pid != GetCurrentProcessId() ||
        (host.is_menu_open && host.is_menu_open(host.ctx, &menu) == VISE_OK && menu) ||
        !position(&x,&y,&wheel)) {
        tracking = false;
        return;
    }
    publish(&host,now,x,y,wheel);
}

VISE_PLUGIN_ENTRY(const vise_host_api_v1 *api, vise_plugin_info_v1 *info) {
    if (!info || !vise_host_compatible(api) || !api->subscribe_event || !api->emit_event ||
        !api->unsubscribe_event || !api->register_tick || !api->unregister_tick)
        return VISE_ERR_ABI_MISMATCH;
    *info = (vise_plugin_info_v1){sizeof(*info),VISE_ABI_MAJOR,VISE_ABI_MINOR,
        VIEW("RTS Pointer"),VIEW("0.4.0"),VIEW("GTA VI RTS")};
    if (!connect_mouse()) {
        api->log(api->ctx, VISE_LOG_WARN, VIEW("[RTS Pointer] GameInput unavailable"));
        disconnect_mouse();
        return VISE_ERR_UNAVAILABLE;
    }
    host=*api;
    vise_status_t result = api->subscribe_event(api->ctx, VIEW("rts03.pointer.active"), enable, NULL, &listener);
    if (result == VISE_OK) {
        result = api->register_tick(api->ctx, poll_mouse, NULL, &ticker);
        if (result != VISE_OK) api->unsubscribe_event(api->ctx, listener);
    }
    if (result != VISE_OK) {
        disconnect_mouse();
        return result;
    }
    api->log(api->ctx, VISE_LOG_INFO, VIEW("[RTS Pointer] GameInput ready + wheel"));
    return VISE_OK;
}

VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *api) {
    api->unregister_tick(api->ctx,ticker);
    api->unsubscribe_event(api->ctx,listener);
    disconnect_mouse();
}
