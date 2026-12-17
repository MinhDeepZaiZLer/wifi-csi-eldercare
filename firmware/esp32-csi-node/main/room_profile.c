#include "room_profile.h"

#include <ctype.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

#include "csi_features.h"
#include "esp_log.h"
#include "esp_timer.h"
#include "nvs.h"
#include "sdkconfig.h"

#define ROOM_PROFILE_NVS_NAMESPACE "room_prof"
#define ROOM_PROFILE_MAGIC 0x52505246u
#define ROOM_PROFILE_VERSION 1
#define ROOM_PROFILE_LIST_MAX 160
#define ROOM_PROFILE_RECENT_ALPHA 0.02f

typedef struct {
    uint32_t magic;
    uint16_t version;
    uint16_t count;
    uint32_t samples;
    float mean[CSI_MODEL_SUBCARRIERS];
    float std[CSI_MODEL_SUBCARRIERS];
    float base_mean;
    float base_std;
} room_profile_blob_t;

static const char *TAG = "room_profile";

static room_profile_blob_t s_active;
static bool s_has_active;
static char s_active_name[ROOM_PROFILE_NAME_MAX];

static bool s_capturing;
static int64_t s_capture_end_us;
static char s_capture_name[ROOM_PROFILE_NAME_MAX];
static uint32_t s_capture_samples;
static double s_sum[CSI_MODEL_SUBCARRIERS];
static double s_sumsq[CSI_MODEL_SUBCARRIERS];

static float s_recent_mean[CSI_MODEL_SUBCARRIERS];
static bool s_recent_valid;
static bool s_boot_capture_pending;

static bool name_valid(const char *name)
{
    if (!name || !name[0]) {
        return false;
    }
    const size_t len = strlen(name);
    if (len >= ROOM_PROFILE_NAME_MAX) {
        return false;
    }
    for (size_t i = 0; i < len; i++) {
        const unsigned char c = (unsigned char)name[i];
        if (!isalnum(c) && c != '_' && c != '-') {
            return false;
        }
    }
    return true;
}

static void profile_key(const char *name, char *key, size_t key_size)
{
    snprintf(key, key_size, "p_%s", name);
}

static bool list_contains(const char *list, const char *name)
{
    const size_t name_len = strlen(name);
    const char *p = list;
    while (p && *p) {
        const char *comma = strchr(p, ',');
        const size_t len = comma ? (size_t)(comma - p) : strlen(p);
        if (len == name_len && strncmp(p, name, name_len) == 0) {
            return true;
        }
        p = comma ? comma + 1 : NULL;
    }
    return false;
}

static void list_add(char *list, size_t list_size, const char *name)
{
    if (list_contains(list, name)) {
        return;
    }
    const size_t used = strlen(list);
    if (used >= list_size) {
        return;
    }
    snprintf(list + used, list_size - used, "%s%s", used ? "," : "", name);
}

static void list_remove(char *list, size_t list_size, const char *name)
{
    char result[ROOM_PROFILE_LIST_MAX] = {0};
    size_t used = 0;
    const char *p = list;
    while (p && *p) {
        const char *comma = strchr(p, ',');
        const size_t len = comma ? (size_t)(comma - p) : strlen(p);
        if (!(len == strlen(name) && strncmp(p, name, len) == 0)) {
            snprintf(result + used, list_size - used, "%s%.*s",
                     used ? "," : "", (int)len, p);
            used = strlen(result);
        }
        p = comma ? comma + 1 : NULL;
    }
    snprintf(list, list_size, "%s", result);
}

static bool list_read(nvs_handle_t handle, char *out, size_t out_size)
{
    out[0] = '\0';
    size_t len = out_size;
    const esp_err_t err = nvs_get_str(handle, "list", out, &len);
    if (err == ESP_ERR_NVS_NOT_FOUND) {
        return true;
    }
    return err == ESP_OK;
}

static bool profile_load(const char *name, room_profile_blob_t *out)
{
    nvs_handle_t handle;
    if (nvs_open(ROOM_PROFILE_NVS_NAMESPACE, NVS_READONLY, &handle) != ESP_OK) {
        return false;
    }

    char key[16];
    profile_key(name, key, sizeof(key));
    size_t len = sizeof(*out);
    const esp_err_t err = nvs_get_blob(handle, key, out, &len);
    nvs_close(handle);

    return err == ESP_OK && len == sizeof(*out) &&
           out->magic == ROOM_PROFILE_MAGIC &&
           out->version == ROOM_PROFILE_VERSION &&
           out->count == CSI_MODEL_SUBCARRIERS;
}

static esp_err_t set_active_name(nvs_handle_t handle, const char *name);

static bool profile_save(const char *name, const room_profile_blob_t *profile)
{
    nvs_handle_t handle;
    if (nvs_open(ROOM_PROFILE_NVS_NAMESPACE, NVS_READWRITE, &handle) != ESP_OK) {
        return false;
    }

    char key[16];
    profile_key(name, key, sizeof(key));

    char list[ROOM_PROFILE_LIST_MAX] = {0};
    list_read(handle, list, sizeof(list));
    list_add(list, sizeof(list), name);

    esp_err_t err = nvs_set_blob(handle, key, profile, sizeof(*profile));
    if (err == ESP_OK) {
        err = nvs_set_str(handle, "list", list);
    }
    if (err == ESP_OK) {
        err = set_active_name(handle, name);
    }
    if (err == ESP_OK) {
        err = nvs_commit(handle);
    }
    nvs_close(handle);
    return err == ESP_OK;
}

static esp_err_t set_active_name(nvs_handle_t handle, const char *name)
{
    return nvs_set_str(handle, "active", name);
}

static bool capture_finish(bool save)
{
    if (!s_capturing) {
        return false;
    }
    s_capturing = false;

    if (!save || s_capture_samples < 10) {
        ESP_LOGW(TAG, "calibration cancelled: samples=%lu",
                 (unsigned long)s_capture_samples);
        return false;
    }

    room_profile_blob_t profile = {0};
    profile.magic = ROOM_PROFILE_MAGIC;
    profile.version = ROOM_PROFILE_VERSION;
    profile.count = CSI_MODEL_SUBCARRIERS;
    profile.samples = s_capture_samples;

    double base_sum = 0.0;
    double std_sum = 0.0;
    for (uint16_t i = 0; i < CSI_MODEL_SUBCARRIERS; i++) {
        const double mean = s_sum[i] / (double)s_capture_samples;
        double variance = s_sumsq[i] / (double)s_capture_samples - mean * mean;
        if (variance < 0.0) {
            variance = 0.0;
        }
        profile.mean[i] = (float)mean;
        profile.std[i] = (float)sqrt(variance);
        base_sum += mean;
        std_sum += profile.std[i];
    }
    profile.base_mean = (float)(base_sum / CSI_MODEL_SUBCARRIERS);
    profile.base_std = (float)(std_sum / CSI_MODEL_SUBCARRIERS);
    if (profile.base_std < 1.0f) {
        profile.base_std = 1.0f;
    }

    if (!profile_save(s_capture_name, &profile)) {
        ESP_LOGE(TAG, "failed to save profile '%s'", s_capture_name);
        return false;
    }

    s_active = profile;
    s_has_active = true;
    snprintf(s_active_name, sizeof(s_active_name), "%s", s_capture_name);
    ESP_LOGI(TAG,
             "calibrated profile='%s' samples=%lu base_mean=%.3f base_std=%.3f",
             s_active_name, (unsigned long)s_capture_samples,
             profile.base_mean, profile.base_std);
    return true;
}

static void calibration_cb(float *amplitudes, uint16_t count)
{
    (void)room_profile_apply(amplitudes, count);
}

void room_profile_init(void)
{
    csi_window_set_calibrator(calibration_cb);

    char name[ROOM_PROFILE_NAME_MAX] = {0};
    bool have_name = false;
    nvs_handle_t handle;
    if (nvs_open(ROOM_PROFILE_NVS_NAMESPACE, NVS_READONLY, &handle) == ESP_OK) {
        size_t len = sizeof(name);
        have_name =
            nvs_get_str(handle, "active", name, &len) == ESP_OK && name_valid(name);
        nvs_close(handle);
    }

    if (have_name) {
        room_profile_blob_t profile;
        if (profile_load(name, &profile)) {
            s_active = profile;
            s_has_active = true;
            snprintf(s_active_name, sizeof(s_active_name), "%s", name);
        }
    }

    if (s_has_active) {
        ESP_LOGI(TAG, "active profile='%s' base_mean=%.3f base_std=%.3f",
                 s_active_name, s_active.base_mean, s_active.base_std);
    } else {
        ESP_LOGW(TAG, "no active room profile; calibration disabled");
    }
}

void room_profile_maybe_start_boot_capture(void)
{
#if CONFIG_ROOM_CALIBRATION_BOOT_MS > 0
    s_boot_capture_pending = true;
    ESP_LOGI(TAG, "boot calibration armed for first CSI packet (%d ms)",
             CONFIG_ROOM_CALIBRATION_BOOT_MS);
#endif
}

bool room_profile_capture_start(const char *name, uint32_t duration_ms)
{
    const char *use_name =
        (name && name[0]) ? name : CONFIG_ROOM_PROFILE_DEFAULT_NAME;
    if (!name_valid(use_name)) {
        ESP_LOGE(TAG, "invalid profile name '%s'", use_name ? use_name : "");
        return false;
    }
    if (duration_ms < 1000) {
        duration_ms = CONFIG_ROOM_CALIBRATION_DEFAULT_MS;
    }

    s_boot_capture_pending = false;
    memset(s_sum, 0, sizeof(s_sum));
    memset(s_sumsq, 0, sizeof(s_sumsq));
    s_capture_samples = 0;
    snprintf(s_capture_name, sizeof(s_capture_name), "%s", use_name);
    s_capture_end_us = esp_timer_get_time() + (int64_t)duration_ms * 1000;
    s_capturing = true;

    ESP_LOGI(TAG, "calibration started: profile='%s' duration=%lu ms",
             s_capture_name, (unsigned long)duration_ms);
    return true;
}

bool room_profile_capture_stop(void)
{
    return capture_finish(true);
}

bool room_profile_is_capturing(void)
{
    return s_capturing;
}

void room_profile_feed_packet(const csi_pkt_t *pkt)
{
    float amplitudes[CSI_MODEL_SUBCARRIERS];
    const uint16_t count =
        csi_pkt_amplitude(pkt, amplitudes, CSI_MODEL_SUBCARRIERS);
    if (count != CSI_MODEL_SUBCARRIERS) {
        return;
    }

    if (!s_recent_valid) {
        memcpy(s_recent_mean, amplitudes, sizeof(s_recent_mean));
        s_recent_valid = true;
    } else {
        for (uint16_t i = 0; i < count; i++) {
            s_recent_mean[i] +=
                ROOM_PROFILE_RECENT_ALPHA * (amplitudes[i] - s_recent_mean[i]);
        }
    }

    if (s_boot_capture_pending && !s_capturing) {
        room_profile_capture_start(CONFIG_ROOM_PROFILE_DEFAULT_NAME,
                                   CONFIG_ROOM_CALIBRATION_BOOT_MS);
    }

    if (!s_capturing) {
        return;
    }

    for (uint16_t i = 0; i < count; i++) {
        s_sum[i] += amplitudes[i];
        s_sumsq[i] += (double)amplitudes[i] * amplitudes[i];
    }
    s_capture_samples++;

    if (esp_timer_get_time() >= s_capture_end_us) {
        (void)capture_finish(true);
    }
}

bool room_profile_apply(float *amplitudes, uint16_t count)
{
    if (!amplitudes || count != CSI_MODEL_SUBCARRIERS || !s_has_active ||
        s_capturing) {
        return false;
    }

    const float max_amp = (float)CONFIG_ROOM_CALIBRATION_MAX_AMP_X10 / 10.0f;
#if CONFIG_ROOM_CALIBRATION_MODE_ZSCORE
    for (uint16_t i = 0; i < count; i++) {
        const float z =
            (amplitudes[i] - s_active.mean[i]) / (s_active.std[i] + 0.5f);
        amplitudes[i] = s_active.base_mean + z * s_active.base_std;
    }
#else
    for (uint16_t i = 0; i < count; i++) {
        amplitudes[i] = amplitudes[i] - s_active.mean[i] + s_active.base_mean;
    }
#endif

    for (uint16_t i = 0; i < count; i++) {
        if (amplitudes[i] < 0.0f) {
            amplitudes[i] = 0.0f;
        } else if (amplitudes[i] > max_amp) {
            amplitudes[i] = max_amp;
        }
    }
    return true;
}

bool room_profile_select(const char *name)
{
    if (!name_valid(name)) {
        return false;
    }
    room_profile_blob_t profile;
    if (!profile_load(name, &profile)) {
        ESP_LOGE(TAG, "profile '%s' not found", name);
        return false;
    }

    s_active = profile;
    s_has_active = true;
    snprintf(s_active_name, sizeof(s_active_name), "%s", name);

    nvs_handle_t handle;
    if (nvs_open(ROOM_PROFILE_NVS_NAMESPACE, NVS_READWRITE, &handle) == ESP_OK) {
        set_active_name(handle, name);
        nvs_commit(handle);
        nvs_close(handle);
    }

    ESP_LOGI(TAG, "selected profile='%s' base_mean=%.3f base_std=%.3f",
             name, profile.base_mean, profile.base_std);
    return true;
}

bool room_profile_auto_select(void)
{
    if (!s_recent_valid) {
        ESP_LOGW(TAG, "auto select needs CSI data");
        return false;
    }

    nvs_handle_t handle;
    if (nvs_open(ROOM_PROFILE_NVS_NAMESPACE, NVS_READONLY, &handle) != ESP_OK) {
        return false;
    }
    char list[ROOM_PROFILE_LIST_MAX] = {0};
    list_read(handle, list, sizeof(list));
    nvs_close(handle);

    char best_name[ROOM_PROFILE_NAME_MAX] = {0};
    double best_distance = 1e9;
    const char *p = list;
    while (p && *p) {
        const char *comma = strchr(p, ',');
        const size_t len = comma ? (size_t)(comma - p) : strlen(p);
        char name[ROOM_PROFILE_NAME_MAX] = {0};
        if (len < sizeof(name)) {
            memcpy(name, p, len);
            room_profile_blob_t profile;
            if (profile_load(name, &profile)) {
                double sum = 0.0;
                for (uint16_t i = 0; i < CSI_MODEL_SUBCARRIERS; i++) {
                    const double z = (s_recent_mean[i] - profile.mean[i]) /
                                     (profile.std[i] + 0.5f);
                    sum += z * z;
                }
                const double distance = sqrt(sum / CSI_MODEL_SUBCARRIERS);
                if (distance < best_distance) {
                    best_distance = distance;
                    snprintf(best_name, sizeof(best_name), "%s", name);
                }
            }
        }
        p = comma ? comma + 1 : NULL;
    }

    const double max_distance =
        (double)CONFIG_ROOM_PROFILE_MATCH_MAX_DIST_X100 / 100.0;
    if (best_name[0] && best_distance <= max_distance) {
        ESP_LOGI(TAG, "auto select '%s' distance=%.3f", best_name,
                 best_distance);
        return room_profile_select(best_name);
    }

    ESP_LOGW(TAG, "no profile within threshold (best='%s' distance=%.3f max=%.2f)",
             best_name[0] ? best_name : "-", best_distance, max_distance);
    return false;
}

bool room_profile_delete(const char *name)
{
    if (!name_valid(name)) {
        return false;
    }

    nvs_handle_t handle;
    if (nvs_open(ROOM_PROFILE_NVS_NAMESPACE, NVS_READWRITE, &handle) != ESP_OK) {
        return false;
    }

    char key[16];
    profile_key(name, key, sizeof(key));
    esp_err_t err = nvs_erase_key(handle, key);
    if (err == ESP_ERR_NVS_NOT_FOUND) {
        err = ESP_OK;
    }

    char list[ROOM_PROFILE_LIST_MAX] = {0};
    list_read(handle, list, sizeof(list));
    list_remove(list, sizeof(list), name);
    if (err == ESP_OK) {
        err = nvs_set_str(handle, "list", list);
    }

    if (s_has_active && strcmp(s_active_name, name) == 0) {
        nvs_erase_key(handle, "active");
        s_has_active = false;
        s_active_name[0] = '\0';
    }

    if (err == ESP_OK) {
        err = nvs_commit(handle);
    }
    nvs_close(handle);
    return err == ESP_OK;
}

void room_profile_list(char *out, size_t out_sz)
{
    if (!out || out_sz == 0) {
        return;
    }
    out[0] = '\0';

    nvs_handle_t handle;
    if (nvs_open(ROOM_PROFILE_NVS_NAMESPACE, NVS_READONLY, &handle) != ESP_OK) {
        snprintf(out, out_sz, "profiles: (nvs unavailable)");
        return;
    }
    char list[ROOM_PROFILE_LIST_MAX] = {0};
    list_read(handle, list, sizeof(list));
    nvs_close(handle);

    size_t used = snprintf(out, out_sz, "profiles:");
    const char *p = list;
    while (p && *p) {
        const char *comma = strchr(p, ',');
        const size_t len = comma ? (size_t)(comma - p) : strlen(p);
        char name[ROOM_PROFILE_NAME_MAX] = {0};
        if (len < sizeof(name)) {
            memcpy(name, p, len);
            const bool active =
                s_has_active && strcmp(name, s_active_name) == 0;
            if (used < out_sz) {
                const int written = snprintf(out + used, out_sz - used,
                                             " %s%s", name, active ? "*" : "");
                if (written > 0) {
                    used += (size_t)written;
                }
            }
        }
        p = comma ? comma + 1 : NULL;
    }
    if (list[0] == '\0') {
        snprintf(out, out_sz, "profiles: (none)");
    }
}

void room_profile_status(char *out, size_t out_sz)
{
    if (!out || out_sz == 0) {
        return;
    }
    if (s_capturing) {
        const int64_t remain_us = s_capture_end_us - esp_timer_get_time();
        const long long remain_s =
            remain_us > 0 ? (long long)(remain_us / 1000000) : 0;
        snprintf(out, out_sz,
                 "capture=%s remaining=%llds samples=%lu active=%s",
                 s_capture_name, remain_s, (unsigned long)s_capture_samples,
                 s_has_active ? s_active_name : "(none)");
    } else {
        const char *mode =
#if CONFIG_ROOM_CALIBRATION_MODE_ZSCORE
            "zscore";
#else
            "subtract";
#endif
        snprintf(out, out_sz, "active=%s samples=%lu mode=%s",
                 s_has_active ? s_active_name : "(none)",
                 (unsigned long)s_active.samples, mode);
    }
}
