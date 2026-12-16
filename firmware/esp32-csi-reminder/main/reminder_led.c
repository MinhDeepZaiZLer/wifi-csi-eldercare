#include "reminder_led.h"

#include "driver/gpio.h"
#include "esp_log.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "sdkconfig.h"

static const char *TAG = "reminder_led";

static gpio_num_t s_led;
static bool s_active = false;
static uint32_t s_times_left = 0;
static uint32_t s_interval_ms = 0;
static int64_t s_next_toggle = 0;
static bool s_state = false;

void reminder_led_init(void)
{
    s_led = (gpio_num_t)CONFIG_REMINDER_LED_GPIO;
    gpio_config_t io = {
        .pin_bit_mask = 1ULL << s_led,
        .mode = GPIO_MODE_OUTPUT,
        .pull_up_en = GPIO_PULLUP_DISABLE,
        .pull_down_en = GPIO_PULLDOWN_DISABLE,
        .intr_type = GPIO_INTR_DISABLE,
    };
    gpio_config(&io);
    gpio_set_level(s_led, CONFIG_REMINDER_LED_ACTIVE_LEVEL ? 0 : 1);
    ESP_LOGI(TAG, "reminder LED on GPIO %d active_level=%d", (int)s_led,
             CONFIG_REMINDER_LED_ACTIVE_LEVEL);
}

static void led_level(bool on)
{
    gpio_set_level(s_led, on ? CONFIG_REMINDER_LED_ACTIVE_LEVEL
                             : (CONFIG_REMINDER_LED_ACTIVE_LEVEL ? 0 : 1));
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
