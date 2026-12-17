#include "reminder_led.h"

#include "esp_log.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "sdkconfig.h"
#include "ws2812_led.h"

#define REMINDER_LED_BRIGHTNESS 255

static const char *TAG = "reminder_led";

static ws2812_led_handle_t s_leds[2];
static int s_pins[2];
static size_t s_led_count;
static bool s_active = false;
static uint32_t s_times_left = 0;
static uint32_t s_interval_ms = 0;
static int64_t s_next_toggle = 0;
static bool s_state = false;

static void led_level(bool on);

void reminder_led_init(void)
{
    const int pins[] = {
        CONFIG_REMINDER_LED_GPIO,
        CONFIG_REMINDER_LED_GPIO_ALT,
    };
    for (size_t i = 0; i < sizeof(pins) / sizeof(pins[0]); i++) {
        if (pins[i] < 0) {
            continue;
        }
        bool duplicate = false;
        for (size_t j = 0; j < s_led_count; j++) {
            if (s_pins[j] == pins[i]) {
                duplicate = true;
                break;
            }
        }
        if (duplicate) {
            continue;
        }
        ws2812_led_handle_t led = ws2812_led_init(pins[i]);
        if (led && s_led_count < sizeof(s_leds) / sizeof(s_leds[0])) {
            s_pins[s_led_count] = pins[i];
            s_leds[s_led_count++] = led;
        }
    }

    if (s_led_count == 0) {
        ESP_LOGE(TAG, "no WS2812 output initialized");
    }
    led_level(false);
    ESP_LOGI(TAG, "reminder LED: WS2812 white, outputs=%u",
             (unsigned)s_led_count);
}

static void led_level(bool on)
{
    const uint8_t value = on ? REMINDER_LED_BRIGHTNESS : 0;
    for (size_t i = 0; i < s_led_count; i++) {
        ws2812_led_set(s_leds[i], value, value, value);
    }
}

void reminder_led_trigger(uint32_t times, uint32_t interval_ms)
{
    s_times_left = times;
    s_interval_ms = interval_ms;
    s_active = true;
    s_next_toggle = esp_timer_get_time();
    ESP_LOGI(TAG, "reminder triggered: times=%lu interval_ms=%lu",
             (unsigned long)times, (unsigned long)interval_ms);
}

void reminder_led_trigger_for_ms(uint32_t duration_ms, uint32_t interval_ms)
{
    if (interval_ms == 0) {
        interval_ms = CONFIG_REMINDER_BLINK_MS;
    }
    const uint32_t cycle_ms = interval_ms * 2;
    uint32_t times = (duration_ms + cycle_ms - 1) / cycle_ms;
    if (times == 0) {
        times = 1;
    }
    reminder_led_trigger(times, interval_ms);
}

void reminder_led_stop(void)
{
    s_active = false;
    s_times_left = 0;
    s_state = false;
    led_level(false);
    ESP_LOGI(TAG, "reminder stopped");
}

static void led_task(void *arg)
{
    (void)arg;
    while (1) {
        int64_t now = esp_timer_get_time();
        if (s_active && s_times_left > 0 && now >= s_next_toggle) {
            s_state = !s_state;
            led_level(s_state);
            if (!s_state) {
                s_times_left--;
            }
            s_next_toggle = now + (int64_t)s_interval_ms * 1000ULL;
        } else if (s_active && s_times_left == 0) {
            led_level(false);
            s_active = false;
            s_state = false;
            ESP_LOGI(TAG, "reminder finished");
        }
        vTaskDelay(pdMS_TO_TICKS(50));
    }
}

void reminder_led_start(void)
{
    xTaskCreate(led_task, "reminder_led", 2048, NULL, 5, NULL);
}
