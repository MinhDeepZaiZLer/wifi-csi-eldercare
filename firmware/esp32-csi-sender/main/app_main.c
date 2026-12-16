#include <string.h>
#include <unistd.h>

#include "esp_log.h"
#include "esp_mac.h"
#include "esp_netif.h"
#include "esp_now.h"
#include "esp_wifi.h"
#include "nvs_flash.h"
#include "sdkconfig.h"

static const char *TAG = "csi-sender";
static const uint8_t SENDER_MAC[6] = {0x1a, 0x00, 0x00, 0x00, 0x00, 0x00};
static const uint8_t RECEIVER_MAC[6] = {0xff, 0xff, 0xff, 0xff, 0xff, 0xff};

static void send_cb(const esp_now_send_info_t *tx_info, esp_now_send_status_t status)
{
    static int logged;
    if (logged < 5) {
        const uint8_t *mac = (tx_info && tx_info->des_addr) ? tx_info->des_addr : RECEIVER_MAC;
        ESP_LOGI(TAG, "send cb mac=" MACSTR " status=%d", MAC2STR(mac), status);
        logged++;
    }
}

static void wifi_init(void)
{
    ESP_ERROR_CHECK(esp_event_loop_create_default());
    ESP_ERROR_CHECK(esp_netif_init());

    wifi_init_config_t cfg = WIFI_INIT_CONFIG_DEFAULT();
    ESP_ERROR_CHECK(esp_wifi_init(&cfg));
    ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_STA));
    ESP_ERROR_CHECK(esp_wifi_set_storage(WIFI_STORAGE_RAM));
    ESP_ERROR_CHECK(esp_wifi_set_mac(WIFI_IF_STA, SENDER_MAC));
    ESP_ERROR_CHECK(esp_wifi_set_bandwidth(WIFI_IF_STA, WIFI_BW_HT20));

    ESP_ERROR_CHECK(esp_wifi_start());
    ESP_ERROR_CHECK(esp_wifi_set_ps(WIFI_PS_NONE));
    ESP_ERROR_CHECK(esp_wifi_set_channel(CONFIG_CSI_CHANNEL, WIFI_SECOND_CHAN_NONE));
}

static void esp_now_init_link(void)
{
    ESP_ERROR_CHECK(esp_now_init());
    ESP_ERROR_CHECK(esp_now_register_send_cb(send_cb));
    ESP_ERROR_CHECK(esp_now_set_pmk((uint8_t *)"pmk1234567890123"));

    esp_now_peer_info_t peer = {
        .channel = CONFIG_CSI_CHANNEL,
        .ifidx = WIFI_IF_STA,
        .encrypt = false,
        .peer_addr = {0xff, 0xff, 0xff, 0xff, 0xff, 0xff},
    };
    ESP_ERROR_CHECK(esp_now_add_peer(&peer));

    esp_now_rate_config_t rate = {
        .phymode = WIFI_PHY_MODE_11G,
        .rate = WIFI_PHY_RATE_6M,
        .ersu = false,
        .dcm = false,
    };
    ESP_ERROR_CHECK(esp_now_set_peer_rate_config(peer.peer_addr, &rate));

    ESP_LOGI(TAG, "ESP-NOW peer rate: 6M legacy OFDM 20MHz");
}

void app_main(void)
{
    esp_err_t ret = nvs_flash_init();
    if (ret == ESP_ERR_NVS_NO_FREE_PAGES || ret == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        ESP_ERROR_CHECK(nvs_flash_erase());
        ret = nvs_flash_init();
    }
    ESP_ERROR_CHECK(ret);

    wifi_init();
    esp_now_init_link();

    uint8_t actual_mac[6];
    uint8_t actual_channel = 0;
    wifi_second_chan_t actual_second = WIFI_SECOND_CHAN_NONE;
    ESP_ERROR_CHECK(esp_wifi_get_mac(WIFI_IF_STA, actual_mac));
    ESP_ERROR_CHECK(esp_wifi_get_channel(&actual_channel, &actual_second));

    ESP_LOGI(TAG, "channel=%d rate=%dHz mac=" MACSTR " actual_mac=" MACSTR
                  " actual_channel=%u second=%d",
             CONFIG_CSI_CHANNEL, CONFIG_SEND_FREQUENCY, MAC2STR(SENDER_MAC),
             MAC2STR(actual_mac), actual_channel, actual_second);

    uint32_t send_errors = 0;
    for (uint32_t count = 0;; count++) {
        esp_err_t err = esp_now_send(RECEIVER_MAC, (const uint8_t *)&count, sizeof(count));
        if (err != ESP_OK) {
            send_errors++;
            if (send_errors <= 5) {
                ESP_LOGW(TAG, "ESP-NOW send failed: %s", esp_err_to_name(err));
            }
        }
        usleep(1000 * 1000 / CONFIG_SEND_FREQUENCY);
    }
}
