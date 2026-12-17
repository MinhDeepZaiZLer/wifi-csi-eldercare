#pragma once

#include <stdbool.h>
#include <stdint.h>

void reminder_led_init(void);
void reminder_led_trigger(uint32_t times, uint32_t interval_ms);
void reminder_led_trigger_for_ms(uint32_t duration_ms, uint32_t interval_ms);
void reminder_led_stop(void);
void reminder_led_start(void);
