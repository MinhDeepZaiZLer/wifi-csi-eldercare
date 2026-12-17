#pragma once

#include <stdbool.h>
#include <stdint.h>

typedef struct ws2812_led_t *ws2812_led_handle_t;

ws2812_led_handle_t ws2812_led_init(int gpio_num);
bool ws2812_led_set(ws2812_led_handle_t handle, uint8_t red, uint8_t green, uint8_t blue);
