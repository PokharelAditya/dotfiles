// One Hyprland window or a Wayland output with no KMS connector. Write native
// frames to ffmpeg; no resident process, temporary images or per-frame QML work.
#define _GNU_SOURCE
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include "ext-image-capture-source-v1.h"
#include "ext-image-copy-capture-v1.h"
#include "hyprland-toplevel-export-v1.h"

// The generated protocols also declare requests accepting foreign handles.
// We only use output sources and Hyprland's numeric window handle request.
const struct wl_interface zwlr_foreign_toplevel_handle_v1_interface = {0};
const struct wl_interface ext_foreign_toplevel_handle_v1_interface = {0};

static struct wl_display *display;
static struct wl_shm *shm;
static struct wl_output *output;
static struct ext_output_image_capture_source_manager_v1 *sources;
static struct ext_image_copy_capture_manager_v1 *copies;
static struct hyprland_toplevel_export_manager_v1 *windows;
static const char *target;
static uint32_t width, height, format = UINT32_MAX;
static bool configured, ready;

static void fail(const char *message) {
    fprintf(stderr, "Wayland capture: %s\n", message);
    exit(1);
}

static const char *pixel_format(uint32_t f) {
    switch (f) {
    case WL_SHM_FORMAT_ARGB8888: case WL_SHM_FORMAT_XRGB8888: return "bgr0";
    case WL_SHM_FORMAT_ABGR8888: case WL_SHM_FORMAT_XBGR8888: return "rgb0";
    case WL_SHM_FORMAT_ARGB2101010: case WL_SHM_FORMAT_XRGB2101010: return "x2rgb10le";
    case WL_SHM_FORMAT_ABGR2101010: case WL_SHM_FORMAT_XBGR2101010: return "x2bgr10le";
    default: return NULL;
    }
}

static int output_event(const void *impl, void *proxy, uint32_t opcode, const struct wl_message *msg, union wl_argument *args) {
    if (!strcmp(msg->name, "name") && !strcmp(args[0].s, target))
        output = proxy;
    return 0;
}

static void global(void *data, struct wl_registry *registry, uint32_t id, const char *name, uint32_t version) {
    if (!strcmp(name, "wl_shm"))
        shm = wl_registry_bind(registry, id, &wl_shm_interface, 1);
    else if (!strcmp(name, "wl_output") && version >= 4) {
        struct wl_proxy *monitor = wl_registry_bind(registry, id, &wl_output_interface, 4);
        wl_proxy_add_dispatcher(monitor, output_event, NULL, NULL);
    } else if (!strcmp(name, "ext_output_image_capture_source_manager_v1"))
        sources = wl_registry_bind(registry, id, &ext_output_image_capture_source_manager_v1_interface, 1);
    else if (!strcmp(name, "ext_image_copy_capture_manager_v1"))
        copies = wl_registry_bind(registry, id, &ext_image_copy_capture_manager_v1_interface, 1);
    else if (!strcmp(name, "hyprland_toplevel_export_manager_v1"))
        windows = wl_registry_bind(registry, id, &hyprland_toplevel_export_manager_v1_interface, 1);
}

static void removed(void *data, struct wl_registry *registry, uint32_t id) {}
static const struct wl_registry_listener registry_events = {global, removed};

// Both protocols report constraints before the client attaches a wl_shm buffer.
static int capture_event(const void *impl, void *proxy, uint32_t opcode, const struct wl_message *msg, union wl_argument *args) {
    const char *name = msg->name;
    if (!strcmp(name, "buffer")) { // hyprland_toplevel_export_frame_v1
        format = args[0].u;
        width = args[1].u;
        height = args[2].u;
        if (args[3].u != width * 4)
            fail("unsupported stride");
    } else if (!strcmp(name, "buffer_size")) { // ext_image_copy_capture_session_v1
        if (configured && (width != args[0].u || height != args[1].u))
            fail("display size changed");
        width = args[0].u;
        height = args[1].u;
    } else if (!strcmp(name, "shm_format") && !configured) {
        const uint32_t f = args[0].u;
        if (pixel_format(f) && (format == UINT32_MAX || f == WL_SHM_FORMAT_XRGB8888 || f == WL_SHM_FORMAT_XBGR8888))
            format = f;
    } else if (!strcmp(name, "buffer_done") || !strcmp(name, "done")) {
        configured = true;
    } else if (!strcmp(name, "ready")) {
        ready = true;
    } else if (!strcmp(name, "failed") || !strcmp(name, "stopped")) {
        fail("source unavailable");
    }
    return 0;
}

static void wait_for(const bool *flag) {
    while (!*flag)
        if (wl_display_dispatch(display) < 0)
            fail("disconnected");
}

static int64_t now_ns(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000000000LL + t.tv_nsec;
}

int main(int argc, char **argv) {
    if (argc != 4)
        fail("expected window|output, source and fps (0 for stills)");
    prctl(PR_SET_PDEATHSIG, SIGTERM);
    alarm(5); // An already-closed window may never deliver its first frame.
    target = argv[2];
    int fps = atoi(argv[3]);
    display = wl_display_connect(NULL);
    if (!display)
        fail("no Wayland display");
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_events, NULL);
    wl_display_roundtrip(display);
    wl_display_roundtrip(display); // wl_output.name

    struct hyprland_toplevel_export_frame_v1 *window = NULL;
    struct ext_image_copy_capture_session_v1 *session = NULL;
    if (!strcmp(argv[1], "window") && windows && !fps) {
        uint32_t handle = (uint32_t)strtoull(target, NULL, 16);
        window = hyprland_toplevel_export_manager_v1_capture_toplevel(windows, 0, handle);
        wl_proxy_add_dispatcher((struct wl_proxy *)window, capture_event, NULL, NULL);
    } else if (!strcmp(argv[1], "output") && output && sources && copies) {
        struct ext_image_capture_source_v1 *source = ext_output_image_capture_source_manager_v1_create_source(sources, output);
        session = ext_image_copy_capture_manager_v1_create_session(copies, source,
            fps ? EXT_IMAGE_COPY_CAPTURE_MANAGER_V1_OPTIONS_PAINT_CURSORS : 0);
        wl_proxy_add_dispatcher((struct wl_proxy *)session, capture_event, NULL, NULL);
    } else {
        fail("source not supported");
    }
    wait_for(&configured);
    if (!shm || !pixel_format(format) || !width || !height || (uint64_t)width * height > INT32_MAX / 8)
        fail("unsupported buffer format or size");

    const int size = width * height * 4, total = fps ? 2 * size : size;
    int fd = memfd_create("quickshell-frame", MFD_CLOEXEC);
    if (fd < 0 || ftruncate(fd, total) < 0)
        fail("buffer allocation failed");
    unsigned char *pixels = mmap(NULL, total, PROT_READ, MAP_SHARED, fd, 0);
    if (pixels == MAP_FAILED)
        fail("buffer mapping failed");
    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, total);
    close(fd);
    struct wl_buffer *buffers[2];
    for (int i = 0; i < (fps ? 2 : 1); ++i)
        buffers[i] = wl_shm_pool_create_buffer(pool, i * size, width, height, width * 4, format);
    wl_shm_pool_destroy(pool);

    int next = 0;
    int64_t deadline = 0;
    struct ext_image_copy_capture_frame_v1 *frame = NULL;
    struct pollfd events = {wl_display_get_fd(display), POLLIN, 0};
    do {
        if (window) {
            hyprland_toplevel_export_frame_v1_copy(window, buffers[0], 1);
        } else if (!frame) {
            frame = ext_image_copy_capture_session_v1_create_frame(session);
            wl_proxy_add_dispatcher((struct wl_proxy *)frame, capture_event, NULL, NULL);
            ext_image_copy_capture_frame_v1_attach_buffer(frame, buffers[next]);
            ext_image_copy_capture_frame_v1_damage_buffer(frame, 0, 0, width, height);
            ext_image_copy_capture_frame_v1_capture(frame);
            wl_display_flush(display);
        }
        if (!deadline) {
            wait_for(&ready);
            alarm(0);
            printf("%s %ux%u\n", pixel_format(format), width, height);
            fflush(stdout);
            deadline = now_ns();
        } else {
            // With no new damage, repeat the last complete frame at the requested FPS.
            // Also drain completed frames when the encoder is behind schedule.
            do {
                int64_t left = deadline - now_ns();
                if (poll(&events, 1, left > 0 ? (left + 999999) / 1000000 : 0) > 0 && wl_display_dispatch(display) < 0)
                    fail("disconnected");
            } while (now_ns() < deadline);
        }
        if (ready) {
            if (frame)
                ext_image_copy_capture_frame_v1_destroy(frame);
            frame = NULL;
            ready = false;
            next ^= 1;
        }
        if (fwrite(pixels + (next ^ 1) * size, 1, size, stdout) != (size_t)size)
            break;
        if (fps)
            deadline += 1000000000LL / fps;
    } while (fps);
    return 0;
}
