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

#include "med_scheduler.h"
#include "med_store.h"
#include "reminder_led.h"
#include "csi_sender.h"

static const char *TAG = "reminder";

#ifndef CONFIG_WIFI_SSID
#define CONFIG_WIFI_SSID ""
#endif
#ifndef CONFIG_WIFI_PASSWORD
#define CONFIG_WIFI_PASSWORD ""
#endif

static void wifi_event_handler(void *arg, esp_event_base_t event_base,
                               int32_t event_id, void *event_data)
{
    (void)arg;
    if (event_base == WIFI_EVENT && event_id == WIFI_EVENT_STA_START) {
        esp_wifi_connect();
    } else if (event_base == WIFI_EVENT &&
               event_id == WIFI_EVENT_STA_DISCONNECTED) {
        wifi_event_sta_disconnected_t *ev = event_data;
        ESP_LOGW(TAG, "WiFi disconnected reason=%d; reconnecting",
                 ev ? ev->reason : -1);
        esp_wifi_connect();
    } else if (event_base == IP_EVENT && event_id == IP_EVENT_STA_GOT_IP) {
        ip_event_got_ip_t *ev = event_data;
        if (ev) {
            ESP_LOGI(TAG, "got IP " IPSTR, IP2STR(&ev->ip_info.ip));
        }
    }
}

static void handle_blink(const char *method, const char *params,
                         char *resp, size_t resp_sz)
{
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
    snprintf(resp, resp_sz,
             "{\"ok\":true,\"method\":\"%s\",\"times\":%lu,\"interval_ms\":%lu}",
             method ? method : "-", (unsigned long)times,
             (unsigned long)interval_ms);
}

static void reminder_rpc_handler(const char *method, const char *params,
                                 char *resp, size_t resp_sz)
{
    ESP_LOGI(TAG, "RPC method=%s params=%s", method ? method : "-",
             params ? params : "-");

    if (method && strcmp(method, "setMedicationSchedule") == 0) {
        med_store_apply_payload(params, resp, resp_sz);
        return;
    }
    if (method && (strcmp(method, "led_blink") == 0 ||
                   strcmp(method, "blink") == 0)) {
        handle_blink(method, params, resp, resp_sz);
        return;
    }
    if (params && (strstr(params, "times") || strstr(params, "interval_ms"))) {
        handle_blink(method, params, resp, resp_sz);
        return;
    }
    snprintf(resp, resp_sz, "{\"ok\":false,\"error\":\"unknown method\"}");
}

static void wifi_connect(void)
{
    ESP_ERROR_CHECK(esp_netif_init());
    ESP_ERROR_CHECK(esp_event_loop_create_default());
    esp_netif_create_default_wifi_sta();

    wifi_init_config_t cfg = WIFI_INIT_CONFIG_DEFAULT();
    ESP_ERROR_CHECK(esp_wifi_init(&cfg));
    ESP_ERROR_CHECK(esp_event_handler_instance_register(
        WIFI_EVENT, ESP_EVENT_ANY_ID, &wifi_event_handler, NULL, NULL));
    ESP_ERROR_CHECK(esp_event_handler_instance_register(
        IP_EVENT, IP_EVENT_STA_GOT_IP, &wifi_event_handler, NULL, NULL));
    ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_STA));
    ESP_ERROR_CHECK(esp_wifi_set_storage(WIFI_STORAGE_RAM));
    ESP_ERROR_CHECK(esp_wifi_set_ps(WIFI_PS_NONE));
    ESP_ERROR_CHECK(esp_wifi_set_bandwidth(WIFI_IF_STA, WIFI_BW_HT20));

    wifi_config_t wc = {0};
    strncpy((char *)wc.sta.ssid, CONFIG_WIFI_SSID, sizeof(wc.sta.ssid) - 1);
    strncpy((char *)wc.sta.password, CONFIG_WIFI_PASSWORD,
            sizeof(wc.sta.password) - 1);
    wc.sta.threshold.authmode = WIFI_AUTH_OPEN;
    ESP_ERROR_CHECK(esp_wifi_set_config(WIFI_IF_STA, &wc));

    ESP_LOGI(TAG, "connecting to SSID '%s'", CONFIG_WIFI_SSID);
    ESP_ERROR_CHECK(esp_wifi_start());
}

static bool wifi_wait_ip(int timeout_ms)
{
    const TickType_t deadline = xTaskGetTickCount() + pdMS_TO_TICKS(timeout_ms);
    while (xTaskGetTickCount() < deadline) {
        esp_netif_t *netif = esp_netif_get_handle_from_ifkey("WIFI_STA_DEF");
        esp_netif_ip_info_t ip;
        if (netif && esp_netif_get_ip_info(netif, &ip) == ESP_OK &&
            ip.ip.addr != 0) {
            return true;
        }
        vTaskDelay(pdMS_TO_TICKS(200));
    }
    return false;
}

static void nvs_init(void)
{
    esp_err_t err = nvs_flash_init();
    if (err == ESP_ERR_NVS_NO_FREE_PAGES ||
        err == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        ESP_ERROR_CHECK(nvs_flash_erase());
        err = nvs_flash_init();
    }
    ESP_ERROR_CHECK(err);
}

void app_main(void)
{
    nvs_init();

    reminder_led_init();
    reminder_led_start();
    if (!med_store_init()) {
        ESP_LOGW(TAG, "medication schedule store had load errors");
    }

    wifi_connect();
    if (!wifi_wait_ip(15000)) {
        ESP_LOGW(TAG, "no IP yet; MQTT will retry when WiFi connects");
    }

    if (!csi_sender_start()) {
        ESP_LOGE(TAG, "CSI sender failed to start; medication reminder remains active");
    }

    if (!tb_client_start()) {
        ESP_LOGE(TAG, "ThingsBoard client failed to start");
    }
    if (!tb_client_subscribe_rpc(reminder_rpc_handler)) {
        ESP_LOGE(TAG, "failed to subscribe to RPC requests");
    }
    med_scheduler_start();

    ESP_LOGI(TAG, "reminder ready: subject=%s room=%s",
             CONFIG_TB_SUBJECT, CONFIG_TB_ROOM);

    while (1) {
        vTaskDelay(pdMS_TO_TICKS(1000));
    }
}
