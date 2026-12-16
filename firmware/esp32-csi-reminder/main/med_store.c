#include "med_store.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "cJSON.h"
#include "esp_log.h"
#include "freertos/FreeRTOS.h"
#include "freertos/semphr.h"
#include "nvs.h"

static const char *TAG = "med_store";
static const char *NVS_NAMESPACE = "med_store";
static const char *NVS_KEY = "schedules";

static med_schedule_t s_schedules[MED_MAX_SCHEDULES];
static int s_count;
static SemaphoreHandle_t s_mutex;
static bool s_ready;

static void copy_str(char *dst, size_t dst_sz, const char *src)
{
    if (!dst || dst_sz == 0) {
        return;
    }
    if (!src) {
        dst[0] = '\0';
        return;
    }
    size_t n = strlen(src);
    if (n >= dst_sz) {
        n = dst_sz - 1;
    }
    memcpy(dst, src, n);
    dst[n] = '\0';
}

static bool equals_ignore_case(const char *a, const char *b)
{
    if (!a || !b) {
        return false;
    }
    while (*a && *b) {
        if (tolower((unsigned char)*a) != tolower((unsigned char)*b)) {
            return false;
        }
        a++;
        b++;
    }
    return *a == '\0' && *b == '\0';
}

static bool parse_hhmm(const char *src, int *hour, int *minute)
{
    int h = 0;
    int m = 0;
    int s = 0;
    if (!src || sscanf(src, "%d:%d:%d", &h, &m, &s) < 2) {
        return false;
    }
    if (h < 0 || h > 23 || m < 0 || m > 59) {
        return false;
    }
    *hour = h;
    *minute = m;
    return true;
}

static bool fill_reminder(cJSON *item, med_reminder_t *out)
{
    if (!cJSON_IsObject(item) || !out) {
        return false;
    }
    cJSON *t = cJSON_GetObjectItem(item, "time");
    if (!cJSON_IsString(t) || !t->valuestring) {
        return false;
    }
    int hour = 0;
    int minute = 0;
    if (!parse_hhmm(t->valuestring, &hour, &minute)) {
        return false;
    }

    memset(out, 0, sizeof(*out));
    out->hour = hour;
    out->minute = minute;
    snprintf(out->time, sizeof(out->time), "%02d:%02d", hour, minute);

    cJSON *rr = cJSON_GetObjectItem(item, "repeatRule");
    if (cJSON_IsString(rr) && rr->valuestring && rr->valuestring[0]) {
        copy_str(out->repeat_rule, sizeof(out->repeat_rule), rr->valuestring);
    } else {
        copy_str(out->repeat_rule, sizeof(out->repeat_rule), "DAILY");
    }

    cJSON *enabled = cJSON_GetObjectItem(item, "enabled");
    out->enabled = cJSON_IsBool(enabled) ? cJSON_IsTrue(enabled) : true;
    return true;
}

static bool parse_schedule(cJSON *obj, med_schedule_t *out)
{
    if (!cJSON_IsObject(obj) || !out) {
        return false;
    }
    memset(out, 0, sizeof(*out));

    cJSON *sid = cJSON_GetObjectItem(obj, "scheduleId");
    if (!cJSON_IsString(sid) || !sid->valuestring || !sid->valuestring[0]) {
        return false;
    }
    copy_str(out->schedule_id, sizeof(out->schedule_id), sid->valuestring);

    cJSON *version = cJSON_GetObjectItem(obj, "version");
    if (cJSON_IsNumber(version)) {
        out->version = version->valueint;
    }

    cJSON *status = cJSON_GetObjectItem(obj, "status");
    if (cJSON_IsString(status) && status->valuestring && status->valuestring[0]) {
        copy_str(out->status, sizeof(out->status), status->valuestring);
    } else {
        copy_str(out->status, sizeof(out->status), "ACTIVE");
    }

    cJSON *name = cJSON_GetObjectItem(obj, "medicineName");
    if (cJSON_IsString(name) && name->valuestring) {
        copy_str(out->medicine_name, sizeof(out->medicine_name), name->valuestring);
    }
    cJSON *dosage = cJSON_GetObjectItem(obj, "dosage");
    if (cJSON_IsString(dosage) && dosage->valuestring) {
        copy_str(out->dosage, sizeof(out->dosage), dosage->valuestring);
    }
    cJSON *start_date = cJSON_GetObjectItem(obj, "startDate");
    if (cJSON_IsString(start_date) && start_date->valuestring) {
        copy_str(out->start_date, sizeof(out->start_date), start_date->valuestring);
    }
    cJSON *end_date = cJSON_GetObjectItem(obj, "endDate");
    if (cJSON_IsString(end_date) && end_date->valuestring) {
        copy_str(out->end_date, sizeof(out->end_date), end_date->valuestring);
    }
    cJSON *tz = cJSON_GetObjectItem(obj, "timezone");
    if (cJSON_IsString(tz) && tz->valuestring) {
        copy_str(out->timezone, sizeof(out->timezone), tz->valuestring);
    }

    cJSON *reminders = cJSON_GetObjectItem(obj, "reminders");
    if (cJSON_IsArray(reminders)) {
        cJSON *item = NULL;
        cJSON_ArrayForEach(item, reminders) {
            if (out->reminder_count >= MED_MAX_REMINDERS) {
                break;
            }
            if (fill_reminder(item, &out->reminders[out->reminder_count])) {
                out->reminder_count++;
            }
        }
    }
    return true;
}

static bool save_locked(void)
{
    cJSON *arr = cJSON_CreateArray();
    if (!arr) {
        return false;
    }
    for (int i = 0; i < s_count; i++) {
        const med_schedule_t *s = &s_schedules[i];
        cJSON *obj = cJSON_CreateObject();
        if (!obj) {
            cJSON_Delete(arr);
            return false;
        }
        cJSON_AddStringToObject(obj, "scheduleId", s->schedule_id);
        cJSON_AddNumberToObject(obj, "version", s->version);
        cJSON_AddStringToObject(obj, "status", s->status);
        cJSON_AddStringToObject(obj, "medicineName", s->medicine_name);
        cJSON_AddStringToObject(obj, "dosage", s->dosage);
        cJSON_AddStringToObject(obj, "startDate", s->start_date);
        cJSON_AddStringToObject(obj, "endDate", s->end_date);
        cJSON_AddStringToObject(obj, "timezone", s->timezone);
        cJSON *rems = cJSON_AddArrayToObject(obj, "reminders");
        if (!rems) {
            cJSON_Delete(obj);
            cJSON_Delete(arr);
            return false;
        }
        for (int j = 0; j < s->reminder_count; j++) {
            const med_reminder_t *r = &s->reminders[j];
            cJSON *rj = cJSON_CreateObject();
            if (!rj) {
                cJSON_Delete(obj);
                cJSON_Delete(arr);
                return false;
            }
            cJSON_AddStringToObject(rj, "time", r->time);
            cJSON_AddStringToObject(rj, "repeatRule", r->repeat_rule);
            cJSON_AddBoolToObject(rj, "enabled", r->enabled);
            cJSON_AddItemToArray(rems, rj);
        }
        cJSON_AddItemToArray(arr, obj);
    }

    char *json = cJSON_PrintUnformatted(arr);
    cJSON_Delete(arr);
    if (!json) {
        return false;
    }

    nvs_handle_t handle;
    esp_err_t err = nvs_open(NVS_NAMESPACE, NVS_READWRITE, &handle);
    if (err == ESP_OK) {
        err = nvs_set_blob(handle, NVS_KEY, json, strlen(json));
        if (err == ESP_OK) {
            err = nvs_commit(handle);
        }
        nvs_close(handle);
    }
    cJSON_free(json);
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "save schedules failed: %s", esp_err_to_name(err));
        return false;
    }
    return true;
}

static bool load_locked(void)
{
    s_count = 0;
    nvs_handle_t handle;
    esp_err_t err = nvs_open(NVS_NAMESPACE, NVS_READONLY, &handle);
    if (err == ESP_ERR_NVS_NOT_FOUND) {
        return true;
    }
    if (err != ESP_OK) {
        ESP_LOGW(TAG, "open NVS failed: %s", esp_err_to_name(err));
        return false;
    }

    size_t len = 0;
    err = nvs_get_blob(handle, NVS_KEY, NULL, &len);
    if (err == ESP_ERR_NVS_NOT_FOUND) {
        nvs_close(handle);
        return true;
    }
    if (err != ESP_OK || len == 0 || len > 65536) {
        nvs_close(handle);
        return err == ESP_OK;
    }

    char *buf = malloc(len + 1);
    if (!buf) {
        nvs_close(handle);
        return false;
    }
    err = nvs_get_blob(handle, NVS_KEY, buf, &len);
    nvs_close(handle);
    if (err != ESP_OK) {
        free(buf);
        return false;
    }
    buf[len] = '\0';

    cJSON *arr = cJSON_Parse(buf);
    free(buf);
    if (!arr || !cJSON_IsArray(arr)) {
        if (arr) {
            cJSON_Delete(arr);
        }
        ESP_LOGW(TAG, "stored schedule blob invalid");
        return false;
    }

    cJSON *item = NULL;
    cJSON_ArrayForEach(item, arr) {
        if (s_count >= MED_MAX_SCHEDULES) {
            break;
        }
        if (parse_schedule(item, &s_schedules[s_count])) {
            s_count++;
        }
    }
    cJSON_Delete(arr);
    return true;
}

bool med_store_init(void)
{
    if (s_ready) {
        return true;
    }
    s_mutex = xSemaphoreCreateMutex();
    if (!s_mutex) {
        ESP_LOGE(TAG, "create mutex failed");
        return false;
    }
    s_ready = true;
    xSemaphoreTake(s_mutex, portMAX_DELAY);
    bool ok = load_locked();
    int count = s_count;
    xSemaphoreGive(s_mutex);
    ESP_LOGI(TAG, "loaded %d stored schedule(s)", count);
    return ok;
}

bool med_store_apply_payload(const char *params_json, char *resp, size_t resp_sz)
{
    if (!resp || resp_sz == 0) {
        return false;
    }
    if (!params_json || !params_json[0]) {
        snprintf(resp, resp_sz, "{\"ok\":false,\"error\":\"missing params\"}");
        return false;
    }
    cJSON *root = cJSON_Parse(params_json);
    if (!root) {
        snprintf(resp, resp_sz, "{\"ok\":false,\"error\":\"invalid json\"}");
        return false;
    }

    med_schedule_t incoming;
    if (!parse_schedule(root, &incoming)) {
        cJSON_Delete(root);
        snprintf(resp, resp_sz, "{\"ok\":false,\"error\":\"missing scheduleId\"}");
        return false;
    }
    cJSON_Delete(root);

    if (!s_ready || !s_mutex) {
        snprintf(resp, resp_sz, "{\"ok\":false,\"error\":\"store not ready\"}");
        return false;
    }

    xSemaphoreTake(s_mutex, portMAX_DELAY);
    int idx = -1;
    for (int i = 0; i < s_count; i++) {
        if (strcmp(s_schedules[i].schedule_id, incoming.schedule_id) == 0) {
            idx = i;
            break;
        }
    }
    if (idx >= 0 && incoming.version < s_schedules[idx].version) {
        snprintf(resp, resp_sz,
                 "{\"ok\":true,\"ignored\":true,\"reason\":\"stale_version\",\"scheduleId\":\"%s\",\"version\":%d}",
                 incoming.schedule_id, incoming.version);
        xSemaphoreGive(s_mutex);
        ESP_LOGW(TAG, "ignored stale schedule %s version=%d current=%d",
                 incoming.schedule_id, incoming.version, s_schedules[idx].version);
        return true;
    }

    if (equals_ignore_case(incoming.status, "DELETED")) {
        if (idx < 0) {
            xSemaphoreGive(s_mutex);
            snprintf(resp, resp_sz,
                     "{\"ok\":true,\"ignored\":true,\"reason\":\"not_found\",\"scheduleId\":\"%s\",\"version\":%d}",
                     incoming.schedule_id, incoming.version);
            return true;
        }
        med_schedule_t removed = s_schedules[idx];
        for (int i = idx; i < s_count - 1; i++) {
            s_schedules[i] = s_schedules[i + 1];
        }
        s_count--;
        if (!save_locked()) {
            for (int i = s_count; i > idx; i--) {
                s_schedules[i] = s_schedules[i - 1];
            }
            s_schedules[idx] = removed;
            s_count++;
            xSemaphoreGive(s_mutex);
            snprintf(resp, resp_sz, "{\"ok\":false,\"error\":\"nvs save failed\"}");
            return false;
        }
        int total = s_count;
        xSemaphoreGive(s_mutex);
        snprintf(resp, resp_sz,
                 "{\"ok\":true,\"removed\":true,\"scheduleId\":\"%s\",\"version\":%d,\"total\":%d}",
                 incoming.schedule_id, incoming.version, total);
        ESP_LOGI(TAG, "removed schedule=%s version=%d total=%d",
                 incoming.schedule_id, incoming.version, total);
        return true;
    }

    bool is_new = idx < 0;
    if (is_new) {
        if (s_count >= MED_MAX_SCHEDULES) {
            xSemaphoreGive(s_mutex);
            snprintf(resp, resp_sz, "{\"ok\":false,\"error\":\"schedule store full\"}");
            return false;
        }
        idx = s_count;
    }

    med_schedule_t backup;
    bool had_backup = !is_new;
    if (had_backup) {
        backup = s_schedules[idx];
    }
    s_schedules[idx] = incoming;
    if (is_new) {
        s_count++;
    }
    if (!save_locked()) {
        if (had_backup) {
            s_schedules[idx] = backup;
        } else {
            s_count--;
        }
        xSemaphoreGive(s_mutex);
        snprintf(resp, resp_sz, "{\"ok\":false,\"error\":\"nvs save failed\"}");
        return false;
    }
    int total = s_count;
    xSemaphoreGive(s_mutex);

    snprintf(resp, resp_sz,
             "{\"ok\":true,\"scheduleId\":\"%s\",\"version\":%d,\"status\":\"%s\",\"reminders\":%d,\"total\":%d}",
             incoming.schedule_id, incoming.version, incoming.status, incoming.reminder_count, total);
    ESP_LOGI(TAG, "stored schedule=%s version=%d status=%s medicine=%s reminders=%d total=%d",
             incoming.schedule_id, incoming.version, incoming.status, incoming.medicine_name,
             incoming.reminder_count, total);
    return true;
}

int med_store_count(void)
{
    int count = 0;
    if (s_ready && s_mutex && xSemaphoreTake(s_mutex, portMAX_DELAY) == pdTRUE) {
        count = s_count;
        xSemaphoreGive(s_mutex);
    }
    return count;
}

bool med_store_get_copy(int index, med_schedule_t *out)
{
    if (!out || index < 0 || !s_ready || !s_mutex) {
        return false;
    }
    bool ok = false;
    if (xSemaphoreTake(s_mutex, portMAX_DELAY) == pdTRUE) {
        if (index < s_count) {
            *out = s_schedules[index];
            ok = true;
        }
        xSemaphoreGive(s_mutex);
    }
    return ok;
}

int med_timezone_offset_minutes(const char *timezone)
{
    if (!timezone || !timezone[0]) {
        return 420;
    }
    if (strcmp(timezone, "Asia/Ho_Chi_Minh") == 0 ||
        strcmp(timezone, "Asia/Saigon") == 0 ||
        strcmp(timezone, "Asia/Bangkok") == 0 ||
        strcmp(timezone, "Asia/Jakarta") == 0 ||
        strcmp(timezone, "Asia/Phnom_Penh") == 0 ||
        strcmp(timezone, "Asia/Vientiane") == 0) {
        return 420;
    }
    if (strcmp(timezone, "UTC") == 0 ||
        strcmp(timezone, "Etc/UTC") == 0 ||
        strcmp(timezone, "GMT") == 0) {
        return 0;
    }
    if (strncmp(timezone, "UTC", 3) == 0 || strncmp(timezone, "GMT", 3) == 0 ||
        timezone[0] == '+' || timezone[0] == '-') {
        const char *p = timezone;
        if (strncmp(p, "UTC", 3) == 0 || strncmp(p, "GMT", 3) == 0) {
            p += 3;
        }
        int sign = 1;
        if (*p == '+') {
            p++;
        } else if (*p == '-') {
            sign = -1;
            p++;
        }
        int h = 0;
        int m = 0;
        if (sscanf(p, "%d:%d", &h, &m) >= 1) {
            if (h > 14) {
                h = 14;
            }
            if (m > 59) {
                m = 59;
            }
            return sign * (h * 60 + m);
        }
    }
    return 420;
}
