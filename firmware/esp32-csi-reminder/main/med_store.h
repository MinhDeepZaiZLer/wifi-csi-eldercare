#pragma once

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#define MED_SCHEDULE_ID_MAX 40
#define MED_MEDICINE_NAME_MAX 64
#define MED_DOSAGE_MAX 32
#define MED_TIMEZONE_MAX 40
#define MED_STATUS_MAX 16
#define MED_DATE_MAX 12
#define MED_TIME_MAX 10
#define MED_REPEAT_MAX 16
#define MED_MAX_SCHEDULES 16
#define MED_MAX_REMINDERS 8

typedef struct {
    char time[MED_TIME_MAX];
    char repeat_rule[MED_REPEAT_MAX];
    bool enabled;
    int hour;
    int minute;
} med_reminder_t;

typedef struct {
    char schedule_id[MED_SCHEDULE_ID_MAX];
    int version;
    char status[MED_STATUS_MAX];
    char medicine_name[MED_MEDICINE_NAME_MAX];
    char dosage[MED_DOSAGE_MAX];
    char start_date[MED_DATE_MAX];
    char end_date[MED_DATE_MAX];
    char timezone[MED_TIMEZONE_MAX];
    int reminder_count;
    med_reminder_t reminders[MED_MAX_REMINDERS];
} med_schedule_t;

bool med_store_init(void);
bool med_store_apply_payload(const char *params_json, char *resp, size_t resp_sz);
int med_store_count(void);
bool med_store_get_copy(int index, med_schedule_t *out);
int med_timezone_offset_minutes(const char *timezone);
