// Exercise the same GameInput entry point and delta publisher as the plugin.
#include "../native/rts_pointer.c"
#include <stdlib.h>
#undef assert
#define assert(expr) do { if (!(expr)) { fprintf(stderr,"Failed: %s\n",#expr); exit(1); } } while(0)

static int events;
static char last[80];
static vise_status_t VISE_CALL receive(void *ctx, vise_str_view_t name, vise_str_view_t json, uint32_t flags) {
    (void)ctx;
    assert(flags==VISE_EVENT_EMIT_EXCLUDE_SELF);
    assert(name.len==strlen("rts03.pointer.delta") && !memcmp(name.data,"rts03.pointer.delta",name.len));
    assert(json.len<sizeof last);
    memcpy(last,json.data,json.len);
    last[json.len]=0;
    ++events;
    return VISE_OK;
}

int main(void) {
    if (!connect_mouse()) {
        puts("GameInputCreate unavailable");
        return 1;
    }
    disconnect_mouse();
    vise_host_api_v1 api={0};
    api.emit_event=receive;
    enable(NULL,VIEW("rts03.pointer.active"),VIEW("true"));
    assert(deadline>GetTickCount64());
    publish(&api,1000,100,300);
    assert(events==1 && !strcmp(last,"{\"dx\":0,\"dy\":0}"));
    publish(&api,1015,100,300);
    assert(events==1);
    publish(&api,1030,105,275);
    assert(events==2 && !strcmp(last,"{\"dx\":5,\"dy\":-25}"));
    publish(&api,1600,500,500);
    publish(&api,1610,50000,500);
    assert(events==2);
    enable(NULL,VIEW("rts03.pointer.active"),VIEW("false"));
    assert(!tracking && !deadline);
    puts("PASS GameInput initialization, stationary and relative movement, gap, discontinuity and disable");
    return 0;
}
