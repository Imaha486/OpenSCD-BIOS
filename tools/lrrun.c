/* Minimal headless libretro frontend used for automated BIOS testing.
 * usage: lrrun core.so sysdir game.cue frames outprefix "frame:btn,frame:btn"
 *   btn: 3=RUN 2=SELECT 8=I 0=II 4=UP 5=DOWN 6=LEFT 7=RIGHT                 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <stdarg.h>
#include <stdbool.h>
#include <dlfcn.h>

struct retro_game_info { const char *path; const void *data; size_t size; const char *meta; };
struct retro_log_callback { void (*log)(int level, const char *fmt, ...); };
struct retro_variable { const char *key; const char *value; };

static const char *sysdir;
static int pixfmt = 0;
static unsigned fw, fh; static size_t fpitch; static uint8_t *fbuf;
static int frame, sched_f[64], sched_b[64], nsched;
static int held[16];

static void logcb(int level, const char *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    if (level >= 1) vfprintf(stderr, fmt, ap);
    va_end(ap);
}
static bool env(unsigned cmd, void *data) {
    switch (cmd) {
    case 3: *(bool *)data = true; return true;
    case 9: case 31: *(const char **)data = sysdir; return true;
    case 10: pixfmt = *(int *)data; return true;
    case 27: ((struct retro_log_callback *)data)->log = logcb; return true;
    case 15: { struct retro_variable *v = data; v->value = NULL; return false; }
    default: return false;
    }
}
static void video(const void *data, unsigned w, unsigned h, size_t pitch) {
    if (!data) return;
    fw = w; fh = h; fpitch = pitch;
    fbuf = realloc(fbuf, pitch * h); memcpy(fbuf, data, pitch * h);
}
static void audio(int16_t l, int16_t r) { (void)l; (void)r; }
static FILE *af;
static size_t audiob(const int16_t *d, size_t n) { if (af) fwrite(d, 4, n, af); return n; }
static void poll(void) {}
static int16_t input(unsigned port, unsigned dev, unsigned idx, unsigned id) {
    (void)idx;
    if (port != 0 || dev != 1 || id >= 16) return 0;
    return held[id] > frame;
}
static void shot(const char *fn) {
    FILE *f = fopen(fn, "wb"); if (!f || !fbuf) return;
    fprintf(f, "P6\n%u %u\n255\n", fw, fh);
    for (unsigned y = 0; y < fh; y++) for (unsigned x = 0; x < fw; x++) {
        uint8_t rgb[3];
        if (pixfmt == 1) { uint32_t p = ((uint32_t *)(fbuf + y * fpitch))[x]; rgb[0] = p >> 16; rgb[1] = p >> 8; rgb[2] = p; }
        else if (pixfmt == 2) { uint16_t p = ((uint16_t *)(fbuf + y * fpitch))[x]; rgb[0] = (p >> 11) << 3; rgb[1] = ((p >> 5) & 63) << 2; rgb[2] = (p & 31) << 3; }
        else { uint16_t p = ((uint16_t *)(fbuf + y * fpitch))[x]; rgb[0] = ((p >> 10) & 31) << 3; rgb[1] = ((p >> 5) & 31) << 3; rgb[2] = (p & 31) << 3; }
        fwrite(rgb, 1, 3, f);
    }
    fclose(f);
}
typedef bool (*env_t)(unsigned, void *);
typedef void (*vid_t)(const void *, unsigned, unsigned, size_t);
typedef void (*as_t)(int16_t, int16_t);
typedef size_t (*ab_t)(const int16_t *, size_t);
typedef void (*ip_t)(void);
typedef int16_t (*is_t)(unsigned, unsigned, unsigned, unsigned);
#define SYM(n) n = dlsym(h, #n); if (!n) { fprintf(stderr, "missing %s\n", #n); return 1; }
int main(int argc, char **argv) {
    if (argc < 6) return 1;
    void *h = dlopen(argv[1], RTLD_NOW); if (!h) { fprintf(stderr, "%s\n", dlerror()); return 1; }
    sysdir = argv[2];
    int frames = atoi(argv[4]);
    if (argc > 6) { char *s = strdup(argv[6]), *t = strtok(s, ",");
        while (t && nsched < 64) { sscanf(t, "%d:%d", &sched_f[nsched], &sched_b[nsched]); nsched++; t = strtok(NULL, ","); } }
    void (*retro_set_environment)(env_t); void (*retro_set_video_refresh)(vid_t);
    void (*retro_set_audio_sample)(as_t); void (*retro_set_audio_sample_batch)(ab_t);
    void (*retro_set_input_poll)(ip_t); void (*retro_set_input_state)(is_t);
    void (*retro_init)(void); bool (*retro_load_game)(const struct retro_game_info *);
    void (*retro_run)(void); void *(*retro_get_memory_data)(unsigned); size_t (*retro_get_memory_size)(unsigned);
    SYM(retro_set_environment) SYM(retro_set_video_refresh) SYM(retro_set_audio_sample)
    SYM(retro_set_audio_sample_batch) SYM(retro_set_input_poll) SYM(retro_set_input_state)
    SYM(retro_init) SYM(retro_load_game) SYM(retro_run) SYM(retro_get_memory_data) SYM(retro_get_memory_size)
    retro_set_environment(env); retro_set_video_refresh(video); retro_set_audio_sample(audio);
    retro_set_audio_sample_batch(audiob); retro_set_input_poll(poll); retro_set_input_state(input);
    retro_init();
    if (getenv("LR_AUDIO")) af = fopen(getenv("LR_AUDIO"), "wb");
    struct retro_game_info gi = { argv[3], NULL, 0, NULL };
    if (!retro_load_game(&gi)) { fprintf(stderr, "load failed\n"); return 2; }
    char fn[512];
    for (frame = 0; frame < frames; frame++) {
        for (int i = 0; i < nsched; i++) if (sched_f[i] == frame) held[sched_b[i] & 15] = frame + 5;
        retro_run();
    }
    snprintf(fn, sizeof fn, "%s.ppm", argv[5]); shot(fn);
    void *ram = retro_get_memory_data(2); size_t rs = retro_get_memory_size(2);
    snprintf(fn, sizeof fn, "%s.ram", argv[5]);
    FILE *f = fopen(fn, "wb"); if (f && ram) { fwrite(ram, 1, rs, f); fclose(f); }
    void *sr = retro_get_memory_data(0); size_t ss = retro_get_memory_size(0);
    snprintf(fn, sizeof fn, "%s.sav", argv[5]);
    f = fopen(fn, "wb"); if (f && sr) { fwrite(sr, 1, ss, f); fclose(f); }
    fprintf(stderr, "done frames=%d ram=%zu sram=%zu video=%ux%u fmt=%d\n", frames, rs, ss, fw, fh, pixfmt);
    return 0;
}
