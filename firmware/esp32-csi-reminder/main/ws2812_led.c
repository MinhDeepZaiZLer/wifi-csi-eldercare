#include "ws2812_led.h"

#include <stdlib.h>

#include "driver/rmt_encoder.h"
#include "driver/rmt_tx.h"
#include "esp_log.h"

#define WS2812_RESOLUTION_HZ 10000000
#define WS2812_T0H_TICKS 3
#define WS2812_T0L_TICKS 9
#define WS2812_T1H_TICKS 9
#define WS2812_T1L_TICKS 3
#define WS2812_RESET_TICKS 250

static const char *TAG = "ws2812";

struct ws2812_led_t {
    rmt_channel_handle_t channel;
    rmt_encoder_handle_t encoder;
    int gpio_num;
};

static void fill_symbols(uint8_t red, uint8_t green, uint8_t blue,
                         rmt_symbol_word_t *symbols)
{
    const uint32_t grb =
        ((uint32_t)green << 16) | ((uint32_t)red << 8) | (uint32_t)blue;
    for (int i = 0; i < 24; i++) {
        const bool one = ((grb >> (23 - i)) & 1u) != 0;
        symbols[i].level0 = 1;
        symbols[i].duration0 = one ? WS2812_T1H_TICKS : WS2812_T0H_TICKS;
        symbols[i].level1 = 0;
        symbols[i].duration1 = one ? WS2812_T1L_TICKS : WS2812_T0L_TICKS;
    }
    symbols[24].level0 = 0;
    symbols[24].duration0 = WS2812_RESET_TICKS / 2;
    symbols[24].level1 = 0;
    symbols[24].duration1 = WS2812_RESET_TICKS / 2;
}

ws2812_led_handle_t ws2812_led_init(int gpio_num)
{
    if (gpio_num < 0) {
        return NULL;
    }

    struct ws2812_led_t *led = calloc(1, sizeof(*led));
    if (!led) {
        return NULL;
    }
    led->gpio_num = gpio_num;

    const rmt_tx_channel_config_t tx_config = {
        .clk_src = RMT_CLK_SRC_DEFAULT,
        .gpio_num = gpio_num,
        .mem_block_symbols = 64,
        .resolution_hz = WS2812_RESOLUTION_HZ,
        .trans_queue_depth = 2,
    };
    esp_err_t err = rmt_new_tx_channel(&tx_config, &led->channel);
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "RMT channel init failed on GPIO %d: %s", gpio_num,
                 esp_err_to_name(err));
        free(led);
        return NULL;
    }

    const rmt_copy_encoder_config_t encoder_config = {};
    err = rmt_new_copy_encoder(&encoder_config, &led->encoder);
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "RMT encoder init failed: %s", esp_err_to_name(err));
        rmt_del_channel(led->channel);
        free(led);
        return NULL;
    }

    err = rmt_enable(led->channel);
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "RMT enable failed: %s", esp_err_to_name(err));
        rmt_del_encoder(led->encoder);
        rmt_del_channel(led->channel);
        free(led);
        return NULL;
    }

    ESP_LOGI(TAG, "WS2812 ready on GPIO %d", gpio_num);
    return led;
}

bool ws2812_led_set(ws2812_led_handle_t handle, uint8_t red, uint8_t green, uint8_t blue)
{
    if (!handle) {
        return false;
    }

    rmt_symbol_word_t symbols[25];
    fill_symbols(red, green, blue, symbols);

    const rmt_transmit_config_t tx_config = {.loop_count = 0};
    esp_err_t err = rmt_transmit(handle->channel, handle->encoder, symbols,
                                sizeof(symbols), &tx_config);
    if (err != ESP_OK) {
        return false;
    }
    return rmt_tx_wait_all_done(handle->channel, 100) == ESP_OK;
}
