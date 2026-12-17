#include "csi_sender.h"

#include "esp_err.h"
#include "esp_log.h"
#include "esp_mac.h"
#include "esp_now.h"
#include "esp_wifi.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "sdkconfig.h"

static const char *TAG = "csi_sender";
static const uint8_t RECEIVER_MAC[6] = {0xff, 0xff, 0xff, 0xff, 0xff, 0xff};

static bool fail_start(const char *action, esp_err_t err)
{
    ESP_LOGE(TAG, "%s failed: %s", action, esp_err_to_name(err));
    esp_now_deinit();
    return false;
}

static void send_cb(const esp_now_send_info_t *tx_info, esp_now_send_status_t status)
{
    static int logged;
    if (logged < 5) {
        const uint8_t *mac = (tx_info && tx_info->des_addr) ? tx_info->des_addr
                                                            : RECEIVER_MAC;
        ESP_LOGI(TAG, "send cb mac=" MACSTR " status=%d", MAC2STR(mac), status);
        logged++;
    }
}

static void sender_task(void *arg)
{
    (void)arg;
    uint32_t seq = 0;
    uint32_t logged_errors = 0;
    const TickType_t period = pdMS_TO_TICKS(1000 / CONFIG_CSI_SEND_FREQUENCY);

    while (1) {
        esp_err_t err = esp_now_send(RECEIVER_MAC, (const uint8_t *)&seq,
                                     sizeof(seq));
        if (err != ESP_OK && logged_errors < 5) {
            ESP_LOGW(TAG, "ESP-NOW send failed: %s", esp_err_to_name(err));
            logged_errors++;
        }
        seq++;
        vTaskDelay(period);
    }
}

bool csi_sender_start(void)
{
    esp_err_t err = esp_now_init();
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "ESP-NOW init failed: %s", esp_err_to_name(err));
        return false;
    }

    err = esp_now_register_send_cb(send_cb);
    if (err != ESP_OK) {
        return fail_start("register send callback", err);
    }

    esp_now_peer_info_t peer = {
        .channel = CONFIG_CSI_CHANNEL,
        .ifidx = WIFI_IF_STA,
        .encrypt = false,
        .peer_addr = {0xff, 0xff, 0xff, 0xff, 0xff, 0xff},
    };
    err = esp_now_add_peer(&peer);
    if (err != ESP_OK && err != ESP_ERR_ESPNOW_EXIST) {
        return fail_start("add broadcast peer", err);
    }

    esp_now_rate_config_t rate = {
        .phymode = WIFI_PHY_MODE_11G,
        .rate = WIFI_PHY_RATE_6M,
        .ersu = false,
        .dcm = false,
    };
    err = esp_now_set_peer_rate_config(peer.peer_addr, &rate);
    if (err != ESP_OK) {
        return fail_start("set peer rate", err);
    }

    BaseType_t created = xTaskCreate(sender_task, "csi_sender", 2048, NULL, 4, NULL);
    if (created != pdPASS) {
        ESP_LOGE(TAG, "failed to create sender task");
        esp_now_deinit();
        return false;
    }

    ESP_LOGI(TAG, "ESP-NOW sender started: channel=%d rate=%dHz",
             CONFIG_CSI_CHANNEL, CONFIG_CSI_SEND_FREQUENCY);
    return true;
}
