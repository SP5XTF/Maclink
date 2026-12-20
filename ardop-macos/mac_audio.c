// Maclink: dźwięk dla ardopcf na macOS (miniaudio → CoreAudio). Licencja MIT.
#define MINIAUDIO_IMPLEMENTATION
#define MA_NO_DECODING
#define MA_NO_ENCODING
#define MA_NO_GENERATION
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_NODE_GRAPH
#define MA_NO_ENGINE
#include "miniaudio.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "mac_audio.h"

// Bufory pierścieniowe: 2 s przy 12 kHz z zapasem.
#define RB_FRAMES 32768

static ma_context ctx;
static int ctx_ready = 0;

static ma_device cap_dev, play_dev;
static int cap_open = 0, play_open = 0;
static ma_pcm_rb cap_rb, play_rb;
static int cap_channels = 1, play_channels = 1;

static int ensure_context(void) {
    if (ctx_ready) return 0;
    if (ma_context_init(NULL, 0, NULL, &ctx) != MA_SUCCESS) return -1;
    ctx_ready = 1;
    return 0;
}

static int ci_contains(const char *hay, const char *needle) {
    size_t n = strlen(needle);
    if (n == 0) return 1;
    for (const char *p = hay; *p; p++) {
        size_t i = 0;
        while (i < n && p[i] && tolower((unsigned char)p[i]) == tolower((unsigned char)needle[i])) i++;
        if (i == n) return 1;
    }
    return 0;
}

static int is_number(const char *s) {
    if (!*s) return 0;
    for (; *s; s++) if (!isdigit((unsigned char)*s)) return 0;
    return 1;
}

int mac_audio_list(int capture, mac_audio_list_cb cb) {
    if (ensure_context() != 0) return -1;
    ma_device_info *play = NULL, *capt = NULL;
    ma_uint32 nplay = 0, ncapt = 0;
    if (ma_context_get_devices(&ctx, &play, &nplay, &capt, &ncapt) != MA_SUCCESS) return -1;
    ma_device_info *list = capture ? capt : play;
    ma_uint32 count = capture ? ncapt : nplay;
    for (ma_uint32 i = 0; i < count; i++) cb((int)i, list[i].name, list[i].isDefault);
    return (int)count;
}

// Wybór urządzenia: nazwa, numer albo domyślne (id = NULL).
static int find_device(int capture, const char *device, ma_device_id *out, char *name, size_t namelen) {
    ma_device_info *play = NULL, *capt = NULL;
    ma_uint32 nplay = 0, ncapt = 0;
    if (ma_context_get_devices(&ctx, &play, &nplay, &capt, &ncapt) != MA_SUCCESS) return -1;
    ma_device_info *list = capture ? capt : play;
    ma_uint32 count = capture ? ncapt : nplay;
    if (device == NULL || !*device || strcmp(device, "ARDOP") == 0 || strcmp(device, "default") == 0) {
        snprintf(name, namelen, "(default)");
        return 0;  // domyślne
    }
    if (is_number(device)) {
        ma_uint32 i = (ma_uint32)atoi(device);
        if (i >= count) return -1;
        *out = list[i].id;
        snprintf(name, namelen, "%s", list[i].name);
        return 1;
    }
    // Najpierw dokładna nazwa, potem fragment.
    for (ma_uint32 i = 0; i < count; i++) {
        if (strcmp(list[i].name, device) == 0) {
            *out = list[i].id;
            snprintf(name, namelen, "%s", list[i].name);
            return 1;
        }
    }
    for (ma_uint32 i = 0; i < count; i++) {
        if (ci_contains(list[i].name, device)) {
            *out = list[i].id;
            snprintf(name, namelen, "%s", list[i].name);
            return 1;
        }
    }
    return -1;
}

static void cap_callback(ma_device *dev, void *out, const void *in, ma_uint32 frames) {
    (void)dev; (void)out;
    const short *src = (const short *)in;
    ma_uint32 left = frames;
    while (left > 0) {
        ma_uint32 chunk = left;
        void *dst;
        if (ma_pcm_rb_acquire_write(&cap_rb, &chunk, &dst) != MA_SUCCESS || chunk == 0) break;  // pełny: gubimy
        memcpy(dst, src, chunk * cap_channels * sizeof(short));
        ma_pcm_rb_commit_write(&cap_rb, chunk);
        src += chunk * cap_channels;
        left -= chunk;
    }
}

static void play_callback(ma_device *dev, void *out, const void *in, ma_uint32 frames) {
    (void)dev; (void)in;
    short *dst = (short *)out;
    ma_uint32 left = frames;
    while (left > 0) {
        ma_uint32 chunk = left;
        void *src;
        if (ma_pcm_rb_acquire_read(&play_rb, &chunk, &src) != MA_SUCCESS || chunk == 0) break;
        memcpy(dst, src, chunk * play_channels * sizeof(short));
        ma_pcm_rb_commit_read(&play_rb, chunk);
        dst += chunk * play_channels;
        left -= chunk;
    }
    if (left > 0) memset(dst, 0, left * play_channels * sizeof(short));  // cisza, gdy nic nie czeka
}

static int open_device(int capture, const char *device, int rate, int channels, char *msg, size_t msglen) {
    if (ensure_context() != 0) {
        snprintf(msg, msglen, "audio context init failed");
        return -1;
    }
    ma_device_id id;
    char name[256];
    int found = find_device(capture, device, &id, name, sizeof(name));
    if (found < 0) {
        snprintf(msg, msglen, "%s device '%s' not found", capture ? "capture" : "playback", device);
        return -1;
    }
    ma_device_config cfg = ma_device_config_init(capture ? ma_device_type_capture : ma_device_type_playback);
    cfg.sampleRate = (ma_uint32)rate;
    cfg.periodSizeInMilliseconds = 20;
    if (capture) {
        cfg.capture.pDeviceID = found ? &id : NULL;
        cfg.capture.format = ma_format_s16;
        cfg.capture.channels = (ma_uint32)channels;
        cfg.dataCallback = cap_callback;
        cap_channels = channels;
        if (ma_pcm_rb_init(ma_format_s16, (ma_uint32)channels, RB_FRAMES, NULL, NULL, &cap_rb) != MA_SUCCESS) {
            snprintf(msg, msglen, "ring buffer failed");
            return -1;
        }
        if (ma_device_init(&ctx, &cfg, &cap_dev) != MA_SUCCESS) {
            ma_pcm_rb_uninit(&cap_rb);
            snprintf(msg, msglen, "cannot open capture device '%s'", name);
            return -1;
        }
        if (ma_device_start(&cap_dev) != MA_SUCCESS) {
            ma_device_uninit(&cap_dev);
            ma_pcm_rb_uninit(&cap_rb);
            snprintf(msg, msglen, "cannot start capture device '%s'", name);
            return -1;
        }
        cap_open = 1;
    } else {
        cfg.playback.pDeviceID = found ? &id : NULL;
        cfg.playback.format = ma_format_s16;
        cfg.playback.channels = (ma_uint32)channels;
        cfg.dataCallback = play_callback;
        play_channels = channels;
        if (ma_pcm_rb_init(ma_format_s16, (ma_uint32)channels, RB_FRAMES, NULL, NULL, &play_rb) != MA_SUCCESS) {
            snprintf(msg, msglen, "ring buffer failed");
            return -1;
        }
        if (ma_device_init(&ctx, &cfg, &play_dev) != MA_SUCCESS) {
            ma_pcm_rb_uninit(&play_rb);
            snprintf(msg, msglen, "cannot open playback device '%s'", name);
            return -1;
        }
        if (ma_device_start(&play_dev) != MA_SUCCESS) {
            ma_device_uninit(&play_dev);
            ma_pcm_rb_uninit(&play_rb);
            snprintf(msg, msglen, "cannot start playback device '%s'", name);
            return -1;
        }
        play_open = 1;
    }
    snprintf(msg, msglen, "%s", name);
    return 0;
}

int mac_audio_open_capture(const char *device, int rate, int channels, char *msg, size_t msglen) {
    mac_audio_close_capture();
    return open_device(1, device, rate, channels, msg, msglen);
}

int mac_audio_open_playback(const char *device, int rate, int channels, char *msg, size_t msglen) {
    mac_audio_close_playback();
    return open_device(0, device, rate, channels, msg, msglen);
}

void mac_audio_close_capture(void) {
    if (!cap_open) return;
    ma_device_uninit(&cap_dev);
    ma_pcm_rb_uninit(&cap_rb);
    cap_open = 0;
}

void mac_audio_close_playback(void) {
    if (!play_open) return;
    ma_device_uninit(&play_dev);
    ma_pcm_rb_uninit(&play_rb);
    play_open = 0;
}

size_t mac_audio_capture_available(void) {
    return cap_open ? ma_pcm_rb_available_read(&cap_rb) : 0;
}

size_t mac_audio_capture_read(short *frames, size_t n) {
    if (!cap_open || ma_pcm_rb_available_read(&cap_rb) < n) return 0;
    size_t done = 0;
    while (done < n) {
        ma_uint32 chunk = (ma_uint32)(n - done);
        void *src;
        if (ma_pcm_rb_acquire_read(&cap_rb, &chunk, &src) != MA_SUCCESS || chunk == 0) break;
        memcpy(frames + done * cap_channels, src, chunk * cap_channels * sizeof(short));
        ma_pcm_rb_commit_read(&cap_rb, chunk);
        done += chunk;
    }
    return done;
}

void mac_audio_capture_discard(void) {
    if (!cap_open) return;
    ma_uint32 avail = ma_pcm_rb_available_read(&cap_rb);
    if (avail) ma_pcm_rb_seek_read(&cap_rb, avail);
}

size_t mac_audio_playback_space(void) {
    return play_open ? ma_pcm_rb_available_write(&play_rb) : 0;
}

size_t mac_audio_playback_write(const short *frames, size_t n) {
    if (!play_open) return 0;
    size_t done = 0;
    while (done < n) {
        ma_uint32 chunk = (ma_uint32)(n - done);
        void *dst;
        if (ma_pcm_rb_acquire_write(&play_rb, &chunk, &dst) != MA_SUCCESS || chunk == 0) break;
        memcpy(dst, frames + done * play_channels, chunk * play_channels * sizeof(short));
        ma_pcm_rb_commit_write(&play_rb, chunk);
        done += chunk;
    }
    return done;
}

size_t mac_audio_playback_pending(void) {
    return play_open ? ma_pcm_rb_available_read(&play_rb) : 0;
}

int mac_audio_playback_channels(void) { return play_channels; }
int mac_audio_capture_channels(void) { return cap_channels; }
