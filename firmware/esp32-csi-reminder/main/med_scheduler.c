#include "med_scheduler.h"

#include <ctype.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "cJSON.h"
#include "driver/gpio.h"
#include "esp_log.h"
#include "esp_netif_sntp.h"
#include "esp_random.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "sdkconfig.h"
#include "tb_client.h"

#include "med_store.h"
#include "reminder_led.h"

#ifndef CONFIG_REMINDER_CONFIRM_GPIO
#define CONFIG_REMINDER_CONFIRM_GPIO -1
#endif
#ifndef CONFIG_REMINDER_CONFIRM_ACTIVE_LEVEL
#define CONFIG_REMINDER_CONFIRM_ACTIVE_LEVEL 0
#endif
#ifndef CONFIG_REMINDER_TRIGGER_GRACE_S
#define CONFIG_REMINDER_TRIGGER_GRACE_S 300
#endif

static const char *TAG = "med_scheduler";

#define MAX_ACTIVE_REMINDERS 8
#define MAX_FIRED_ENTRIES 128
#define MAX_PENDING_CONFIRMATIONS 8

typedef struct {
    char schedule_id[MED_SCHEDULE_ID_MAX];
    char medicine_name[MED_MEDICINE_NAME_MAX];
    time_t scheduled_utc;
} active_reminder_t;

typedef struct {
    char schedule_id[MED_SCHEDULE_ID_MAX];
    char time[MED_TIME_MAX];
    int year;
    int month;
    int day;
    bool used;
} fired_entry_t;

static active_reminder_t s_active[MAX_ACTIVE_REMINDERS];
static int s_active_count;
static fired_entry_t s_fired[MAX_FIRED_ENTRIES];
static int s_fired_next;
static char *s_pending[MAX_PENDING_CONFIRMATIONS];
static int s_pending_count;
static uint32_t s_message_seq;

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

static bool is_daily_rule(const char *rule)
{
    return !rule || rule[0] == '\0' || equals_ignore_case(rule, "DAILY");
}

static int64_t days_from_civil(int y, unsigned m, unsigned d)
{
    y -= m <= 2;
    const int era = (y >= 0 ? y : y - 399) / 400;
    const unsigned yoe = (unsigned)(y - era * 400);
    const unsigned doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
    const unsigned doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    return (int64_t)era * 146097 + (int64_t)doe - 719468;
}

static bool parse_date_days(const char *src, int64_t *out_days)
{
    if (!src || !src[0] || !out_days) {
        return false;
    }
    int y = 0;
    int m = 0;
    int d = 0;
    if (sscanf(src, "%d-%d-%d", &y, &m, &d) != 3) {
        return false;
    }
    if (m < 1 || m > 12 || d < 1 || d > 31) {
        return false;
    }
    *out_days = days_from_civil(y, (unsigned)m, (unsigned)d);
    return true;
}

static void format_iso8601_utc(time_t t, char *out, size_t out_sz)
{
    struct tm tm_utc;
    gmtime_r(&t, &tm_utc);
    strftime(out, out_sz, "%Y-%m-%dT%H:%M:%SZ", &tm_utc);
}

static bool fired_seen_or_add(const char *schedule_id, const char *time,
                              int year, int month, int day)
{
    for (int i = 0; i < MAX_FIRED_ENTRIES; i++) {
        const fired_entry_t *e = &s_fired[i];
        if (e->used && e->year == year && e->month == month && e->day == day &&
            strcmp(e->time, time) == 0 && strcmp(e->schedule_id, schedule_id) == 0) {
            return true;
        }
    }
    fired_entry_t *slot = &s_fired[s_fired_next];
    memset(slot, 0, sizeof(*slot));
    slot->used = true;
    slot->year = year;
    slot->month = month;
    slot->day = day;
    copy_str(slot->schedule_id, sizeof(slot->schedule_id), schedule_id);
    copy_str(slot->time, sizeof(slot->time), time);
    s_fired_next = (s_fired_next + 1) % MAX_FIRED_ENTRIES;
    return false;
}

static void enqueue_active(const med_schedule_t *schedule, time_t scheduled_utc)
{
    if (!schedule) {
        return;
    }
    if (s_active_count >= MAX_ACTIVE_REMINDERS) {
        memmove(&s_active[0], &s_active[1],
                sizeof(s_active[0]) * (MAX_ACTIVE_REMINDERS - 1));
        s_active_count = MAX_ACTIVE_REMINDERS - 1;
    }
    active_reminder_t *a = &s_active[s_active_count++];
    memset(a, 0, sizeof(*a));
    copy_str(a->schedule_id, sizeof(a->schedule_id), schedule->schedule_id);
    copy_str(a->medicine_name, sizeof(a->medicine_name), schedule->medicine_name);
    a->scheduled_utc = scheduled_utc;
}

static bool publish_or_queue(const char *json)
{
    if (!json) {
        return false;
    }
    if (tb_client_is_connected() && tb_client_publish_telemetry_json(json)) {
        return true;
    }
    if (s_pending_count >= MAX_PENDING_CONFIRMATIONS) {
        ESP_LOGW(TAG, "pending confirmation queue full; dropping oldest");
        free(s_pending[0]);
        memmove(&s_pending[0], &s_pending[1],
                sizeof(s_pending[0]) * (MAX_PENDING_CONFIRMATIONS - 1));
        s_pending_count = MAX_PENDING_CONFIRMATIONS - 1;
    }
    size_t len = strlen(json);
    char *copy = malloc(len + 1);
    if (!copy) {
        return false;
    }
    memcpy(copy, json, len + 1);
    s_pending[s_pending_count++] = copy;
    ESP_LOGW(TAG, "MQTT offline; queued confirmation (%d pending)", s_pending_count);
    return false;
}

static void flush_pending_confirmations(void)
{
    while (s_pending_count > 0 && tb_client_is_connected()) {
        if (!tb_client_publish_telemetry_json(s_pending[0])) {
            break;
        }
        ESP_LOGI(TAG, "published queued confirmation (%d left)", s_pending_count - 1);
        free(s_pending[0]);
        memmove(&s_pending[0], &s_pending[1],
                sizeof(s_pending[0]) * (s_pending_count - 1));
        s_pending_count--;
    }
}

static void confirm_oldest_active(void)
{
    if (s_active_count <= 0) {
        ESP_LOGI(TAG, "confirm button pressed with no active reminder");
        return;
    }
    active_reminder_t a = s_active[0];
    memmove(&s_active[0], &s_active[1], sizeof(s_active[0]) * (s_active_count - 1));
    s_active_count--;

    time_t now = time(NULL);
    char scheduled_iso[32];
    char confirmed_iso[32];
    format_iso8601_utc(a.scheduled_utc, scheduled_iso, sizeof(scheduled_iso));
    format_iso8601_utc(now, confirmed_iso, sizeof(confirmed_iso));

    char message_id[64];
    snprintf(message_id, sizeof(message_id), "esp32-%08lx-%lu",
             (unsigned long)esp_random(), (unsigned long)++s_message_seq);

    cJSON *root = cJSON_CreateObject();
    if (root) {
        cJSON_AddStringToObject(root, "event", "medication_confirmation");
        cJSON_AddStringToObject(root, "eventType", "MEDICATION_CONFIRMATION");
        cJSON_AddStringToObject(root, "messageId", message_id);
        cJSON_AddStringToObject(root, "scheduleId", a.schedule_id);
        cJSON_AddStringToObject(root, "medicineName", a.medicine_name);
        cJSON_AddStringToObject(root, "result", "TAKEN");
        cJSON_AddStringToObject(root, "scheduledAt", scheduled_iso);
        cJSON_AddStringToObject(root, "confirmedAt", confirmed_iso);
        cJSON_AddStringToObject(root, "source", "esp32-reminder");
        char *json = cJSON_PrintUnformatted(root);
        cJSON_Delete(root);
        if (json) {
            ESP_LOGI(TAG, "confirmed schedule=%s scheduledAt=%s",
                     a.schedule_id, scheduled_iso);
            publish_or_queue(json);
            cJSON_free(json);
        }
    }

    reminder_led_stop();
    if (s_active_count > 0) {
        reminder_led_trigger_for_ms(CONFIG_REMINDER_LED_DURATION_MS, CONFIG_REMINDER_BLINK_MS);
    }
}

static void check_schedules(time_t now)
{
    int count = med_store_count();
    for (int i = 0; i < count; i++) {
        med_schedule_t schedule;
        if (!med_store_get_copy(i, &schedule)) {
            continue;
        }
        int offset_min = med_timezone_offset_minutes(schedule.timezone);
        int64_t offset_sec = (int64_t)offset_min * 60;
        time_t local_now = (time_t)((int64_t)now + offset_sec);
        struct tm local_tm;
        gmtime_r(&local_now, &local_tm);
        int year = local_tm.tm_year + 1900;
        int month = local_tm.tm_mon + 1;
        int day = local_tm.tm_mday;

        if (schedule.status[0] && !equals_ignore_case(schedule.status, "ACTIVE")) {
            continue;
        }
        int64_t today_days = days_from_civil(year, (unsigned)month, (unsigned)day);
        int64_t start_days = 0;
        int64_t end_days = 0;
        if (parse_date_days(schedule.start_date, &start_days) && today_days < start_days) {
            continue;
        }
        if (parse_date_days(schedule.end_date, &end_days) && today_days > end_days) {
            continue;
        }

        for (int j = 0; j < schedule.reminder_count; j++) {
            const med_reminder_t *r = &schedule.reminders[j];
            if (!r->enabled || !is_daily_rule(r->repeat_rule)) {
                continue;
            }
            int64_t sched_local =
                days_from_civil(year, (unsigned)month, (unsigned)day) * 86400 +
                (int64_t)r->hour * 3600 + (int64_t)r->minute * 60;
            time_t sched_utc = (time_t)(sched_local - offset_sec);
            int64_t n = (int64_t)now;
            int64_t s = (int64_t)sched_utc;
            if (n < s || n >= s + (int64_t)CONFIG_REMINDER_TRIGGER_GRACE_S) {
                continue;
            }
            if (fired_seen_or_add(schedule.schedule_id, r->time, year, month, day)) {
                continue;
            }

            enqueue_active(&schedule, sched_utc);
            char sched_iso[32];
            format_iso8601_utc(sched_utc, sched_iso, sizeof(sched_iso));
            ESP_LOGI(TAG, "REMINDER schedule=%s medicine=%s dosage=%s time=%s (%s UTC) tz=%s",
                     schedule.schedule_id,
                     schedule.medicine_name[0] ? schedule.medicine_name : "-",
                     schedule.dosage[0] ? schedule.dosage : "-",
                     r->time, sched_iso,
                     schedule.timezone[0] ? schedule.timezone : "default");
            reminder_led_trigger_for_ms(CONFIG_REMINDER_LED_DURATION_MS, CONFIG_REMINDER_BLINK_MS);
        }
    }
}

#if CONFIG_REMINDER_CONFIRM_GPIO >= 0
static bool s_btn_prev_down;
static bool s_btn_reported;
static int64_t s_btn_last_change_us;

static void confirm_button_init(void)
{
    gpio_num_t pin = (gpio_num_t)CONFIG_REMINDER_CONFIRM_GPIO;
    gpio_config_t io = {
        .pin_bit_mask = 1ULL << pin,
        .mode = GPIO_MODE_INPUT,
        .pull_up_en = CONFIG_REMINDER_CONFIRM_ACTIVE_LEVEL == 0
                          ? GPIO_PULLUP_ENABLE
                          : GPIO_PULLUP_DISABLE,
        .pull_down_en = CONFIG_REMINDER_CONFIRM_ACTIVE_LEVEL != 0
                           ? GPIO_PULLDOWN_ENABLE
                           : GPIO_PULLDOWN_DISABLE,
        .intr_type = GPIO_INTR_DISABLE,
    };
    gpio_config(&io);
    int level = gpio_get_level(pin);
    s_btn_prev_down = (level == CONFIG_REMINDER_CONFIRM_ACTIVE_LEVEL);
    s_btn_reported = false;
    s_btn_last_change_us = esp_timer_get_time();
    ESP_LOGI(TAG, "confirm button GPIO=%d active_level=%d",
             (int)CONFIG_REMINDER_CONFIRM_GPIO, CONFIG_REMINDER_CONFIRM_ACTIVE_LEVEL);
}

static bool confirm_button_pressed_edge(void)
{
    gpio_num_t pin = (gpio_num_t)CONFIG_REMINDER_CONFIRM_GPIO;
    bool down = gpio_get_level(pin) == CONFIG_REMINDER_CONFIRM_ACTIVE_LEVEL;
    int64_t now = esp_timer_get_time();
    if (down != s_btn_prev_down) {
        s_btn_prev_down = down;
        s_btn_last_change_us = now;
        s_btn_reported = false;
        return false;
    }
    if (down && !s_btn_reported && now - s_btn_last_change_us >= 50000) {
        s_btn_reported = true;
        return true;
    }
    return false;
}
#else
static void confirm_button_init(void)
{
    ESP_LOGI(TAG, "confirm button disabled");
}

static bool confirm_button_pressed_edge(void)
{
    return false;
}
#endif

static void sntp_start(void)
{
    esp_sntp_config_t config = ESP_NETIF_SNTP_DEFAULT_CONFIG("time.google.com");
    esp_err_t err = esp_netif_sntp_init(&config);
    if (err != ESP_OK) {
        ESP_LOGW(TAG, "SNTP init failed: %s", esp_err_to_name(err));
    } else {
        ESP_LOGI(TAG, "SNTP started");
    }
}

static void scheduler_task(void *arg)
{
    (void)arg;
    sntp_start();
    confirm_button_init();

    bool time_logged = false;
    int64_t last_wait_log = 0;

    while (1) {
        flush_pending_confirmations();

        time_t now = time(NULL);
        if (now >= 1700000000) {
            if (!time_logged) {
                char iso[32];
                format_iso8601_utc(now, iso, sizeof(iso));
                ESP_LOGI(TAG, "time synced: %s", iso);
                time_logged = true;
            }
            check_schedules(now);
        } else {
            int64_t now_us = esp_timer_get_time();
            if (now_us - last_wait_log >= 10LL * 1000 * 1000) {
                ESP_LOGW(TAG, "waiting for SNTP time sync");
                last_wait_log = now_us;
            }
        }

        if (confirm_button_pressed_edge()) {
            confirm_oldest_active();
        }
        vTaskDelay(pdMS_TO_TICKS(50));
    }
}

void med_scheduler_start(void)
{
    xTaskCreate(scheduler_task, "med_scheduler", 4096, NULL, 5, NULL);
}
