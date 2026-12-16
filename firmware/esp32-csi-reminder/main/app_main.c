#include <string.h>

#include "cJSON.h"
#include "esp_event.h"
#include "esp_log.h"
#include "esp_netif.h"
#include "esp_wifi.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "nvs_flash.h"
#include "sdkconfig.h"
#include "tb_client.h"

#include "reminder_led.h"

static const char *TAG = "reminder";

#ifndef CONFIG_WIFI_SSID
#define CONFIG_WIFI_SSID ""
#endif
#ifndef CONFIG_WIFI_PASSWORD
#define CONFIG_WIFI_PASSWORD ""
#endif

static void reminder_rpc_handler(const char *method, const char *params,
                                 char *resp, size_t resp_sz)
{
    ESP_LOGI(TAG, "RPC method=%s params=%s", method ? method : "-",
             params ? params : "-");

    uint32_t times = CONFIG_REMINDER_BLINK_TIMES;
    uint32_t interval_ms = CONFIG_REMINDER_BLINK_MS;

    if (params) {
        cJSON *obj = cJSON_Parse(params);
        if (obj) {
            cJSON *t = cJSON_GetObjectItem(obj, "times");
            if (t && cJSON_IsNumber(t)) {
                times = (uint32_t)t->valueint;
            }
            cJSON *i = cJSON_GetObjectItem(obj, "interval_ms");
            if (i && cJSON_IsNumber(i)) {
                interval_ms = (uint32_t)i->valueint;
            }
            cJSON_Delete(obj);
        }
    }

    if (times == 0) {
        times = 1;
    }
    if (interval_ms < 50) {
        interval_ms = 50;
    }

    reminder_led_trigger(times, interval_ms);
    snprintf(resp, resp_sz, "{\"ok\":true,\"method\":\"%s\",\"times\":%lu,\"interval_ms\":%lu}",
             method ? method : "-", (unsigned long)times, (unsigned long)interval_ms);
}

static void wifi_connect(void)
{
    ESP_ERROR_CHECK(esp_netif_init());
    ESP_ERROR_CHECK(esp_event_loop_create_default());
    esp_netif_create_default_wifi_sta();

    wifi_init_config_t cfg = WIFI_INIT_CONFIG_DEFAULT();
    ESP_ERROR_CHECK(esp_wifi_init(&cfg));
    ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_STA));
    ESP_ERROR_CHECK(esp_wifi_set_storage(WIFI_STORAGE_RAM));
    ESP_ERROR_CHECK(esp_wifi_set_ps(WIFI_PS_NONE));

    wifi_config_t wc = {0};
    strncpy((char *)wc.sta.ssid, CONFIG_WIFI_SSID, sizeof(wc.sta.ssid) - 1);
    strncpy((char *)wc.sta.password, CONFIG_WIFI_PASSWORD, sizeof(wc.sta.password) - 1);
    wc.sta.threshold.authmode = WIFI_AUTH_OPEN;
    ESP_ERROR_CHECK(esp_wifi_set_config(WIFI_IF_STA, &wc));

    ESP_LOGI(TAG, "connecting to SSID '%s'", CONFIG_WIFI_SSID);
    ESP_ERROR_CHECK(esp_wifi_start());
    ESP_ERROR_CHECK(esp_wifi_connect());

    const TickType_t deadline = xTaskGetTickCount() + pdMS_TO_TICKS(30000);
    while (xTaskGetTickCount() < deadline) {
        esp_netif_t *netif = esp_netif_get_handle_from_ifkey("WIFI_STA_DEF");
        esp_netif_ip_info_t ip;
        if (netif && esp_netif_get_ip_info(netif, &ip) == ESP_OK && ip.ip.addr != 0) {
            ESP_LOGI(TAG, "got IP " IPSTR, IP2STR(&ip.ip));
            return;
        }
        vTaskDelay(pdMS_TO_TICKS(200));
    }
    ESP_LOGW(TAG, "no IP yet; MQTT will retry");
}

void app_main(void)
{
    ESP_ERROR_CHECK(nvs_flash_init());
    wifi_connect();

    reminder_led_init();
    reminder_led_start();

    if (!tb_client_start()) {
        ESP_LOGE(TAG, "ThingsBoard client failed to start");
    }
    if (!tb_client_subscribe_rpc(reminder_rpc_handler)) {
        ESP_LOGE(TAG, "failed to subscribe to RPC requests");
    }

    ESP_LOGI(TAG, "reminder ready: subject=%s room=%s", CONFIG_TB_SUBJECT, CONFIG_TB_ROOM);

    while (1) {
        vTaskDelay(pdMS_TO_TICKS(1000));
    }
}
