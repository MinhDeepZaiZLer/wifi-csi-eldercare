#include "fall_gate.h"

#include <stddef.h>
#include <string.h>

static bool cooldown_elapsed(const fall_gate_t *gate, int64_t now_us)
{
    if (!gate->has_event || gate->cfg.cooldown_us == 0) {
        return true;
    }
    if (now_us <= gate->last_event_us) {
        return false;
    }
    return (uint64_t)(now_us - gate->last_event_us) >= gate->cfg.cooldown_us;
}

void fall_gate_init(fall_gate_t *gate, const fall_gate_config_t *cfg)
{
    if (!gate || !cfg) {
        return;
    }
    memset(gate, 0, sizeof(*gate));
    gate->cfg = *cfg;
    if (gate->cfg.confirm_samples == 0) {
        gate->cfg.confirm_samples = 1;
    }
    if (gate->cfg.rearm_samples == 0) {
        gate->cfg.rearm_samples = 1;
    }
    gate->armed = true;
}

fall_gate_event_t fall_gate_update(fall_gate_t *gate, int64_t now_us, bool raw_fall)
{
    if (!gate) {
        return FALL_GATE_EVENT_NONE;
    }

    if (raw_fall) {
        gate->clear_samples = 0;
        if (gate->fall_samples < UINT32_MAX) {
            gate->fall_samples++;
        }

        if (gate->armed && !gate->active &&
            gate->fall_samples >= gate->cfg.confirm_samples) {
            gate->active = true;
            gate->armed = false;
            if (cooldown_elapsed(gate, now_us)) {
                gate->has_event = true;
                gate->last_event_us = now_us;
                return FALL_GATE_EVENT_CONFIRMED;
            }
        }
    } else {
        gate->fall_samples = 0;
        if (gate->clear_samples < UINT32_MAX) {
            gate->clear_samples++;
        }

        if (gate->clear_samples >= gate->cfg.rearm_samples) {
            gate->active = false;
            gate->armed = true;
        }
    }

    return FALL_GATE_EVENT_NONE;
}

const char *fall_gate_state_name(const fall_gate_t *gate)
{
    if (!gate) {
        return "unknown";
    }
    if (gate->active) {
        return "active";
    }
    if (gate->fall_samples > 0) {
        return "candidate";
    }
    if (!gate->armed) {
        return "waiting_rearm";
    }
    return "armed";
}
