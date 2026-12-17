#pragma once

#include <stdbool.h>
#include <stdint.h>

typedef struct {
    uint32_t confirm_samples;
    uint32_t rearm_samples;
    uint64_t cooldown_us;
} fall_gate_config_t;

typedef struct {
    fall_gate_config_t cfg;
    uint32_t fall_samples;
    uint32_t clear_samples;
    int64_t last_event_us;
    bool active;
    bool armed;
    bool has_event;
} fall_gate_t;

typedef enum {
    FALL_GATE_EVENT_NONE = 0,
    FALL_GATE_EVENT_CONFIRMED,
} fall_gate_event_t;

void fall_gate_init(fall_gate_t *gate, const fall_gate_config_t *cfg);
fall_gate_event_t fall_gate_update(fall_gate_t *gate, int64_t now_us, bool raw_fall);
const char *fall_gate_state_name(const fall_gate_t *gate);
