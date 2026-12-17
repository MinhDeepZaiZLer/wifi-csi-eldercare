#include <stdio.h>
#include <string.h>

#include "cJSON.h"
#include "csi_capture.h"
#include "csi_ring.h"
#include "esp_log.h"
#include "esp_wifi.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "infer.h"
#include "infer_task.h"
#include "nvs_flash.h"
#include "room_profile.h"
#include "sdkconfig.h"
#include "tb_client.h"
#include "tb_sim_task.h"
#include "uart_out.h"
#include "wifi_setup.h"

#ifndef CONFIG_UART_CSV_ENABLE
#define CONFIG_UART_CSV_ENABLE 0
#endif

static const char *TAG = "csi-node";

#if CONFIG_LINK_MODE_WIFI_MQTT
static void rpc_reply(char *resp, size_t resp_sz, bool ok, const char *message)
{
    cJSON *root = cJSON_CreateObject();
    if (!root) {
        snprintf(resp, resp_sz, "{\"ok\":%s}", ok ? "true" : "false");
        return;
    }
    cJSON_AddBoolToObject(root, "ok", ok);
    if (message) {
        cJSON_AddStringToObject(root, "message", message);
    }
    char *json = cJSON_PrintUnformatted(root);
    if (json) {
        snprintf(resp, resp_sz, "%s", json);
        cJSON_free(json);
    }
    cJSON_Delete(root);
}

static const char *rpc_name(cJSON *params)
{
    cJSON *name =
        params ? cJSON_GetObjectItemCaseSensitive(params, "name") : NULL;
    return cJSON_IsString(name) ? name->valuestring : NULL;
}

static void node_rpc_handler(const char *method, const char *params,
                             char *resp, size_t resp_sz)
{
    cJSON *obj = (params && params[0]) ? cJSON_Parse(params) : NULL;
    char message[256] = "failed";
    bool ok = false;

    if (strcmp(method, "roomCalibrationStart") == 0) {
        int duration_s = CONFIG_ROOM_CALIBRATION_DEFAULT_MS / 1000;
        cJSON *duration =
            obj ? cJSON_GetObjectItemCaseSensitive(obj, "duration_s") : NULL;
        if (cJSON_IsNumber(duration)) {
            duration_s = (int)duration->valuedouble;
        }
        ok = room_profile_capture_start(rpc_name(obj),
                                        (uint32_t)duration_s * 1000U);
        room_profile_status(message, sizeof(message));
    } else if (strcmp(method, "roomCalibrationStop") == 0) {
        ok = room_profile_capture_stop();
        room_profile_status(message, sizeof(message));
    } else if (strcmp(method, "roomProfileStatus") == 0) {
        room_profile_status(message, sizeof(message));
        ok = true;
    } else if (strcmp(method, "roomProfileList") == 0) {
        room_profile_list(message, sizeof(message));
        ok = true;
    } else if (strcmp(method, "roomProfileSelect") == 0) {
        ok = room_profile_select(rpc_name(obj));
        snprintf(message, sizeof(message), ok ? "selected" : "profile not found");
    } else if (strcmp(method, "roomProfileDelete") == 0) {
        ok = room_profile_delete(rpc_name(obj));
        snprintf(message, sizeof(message), ok ? "deleted" : "delete failed");
    } else if (strcmp(method, "roomProfileAuto") == 0) {
        ok = room_profile_auto_select();
        room_profile_status(message, sizeof(message));
    } else {
        snprintf(message, sizeof(message), "unknown method");
    }

    cJSON_Delete(obj);
    rpc_reply(resp, resp_sz, ok, message);
}
#endif

void app_main(void)
{
    esp_err_t ret = nvs_flash_init();
    if (ret == ESP_ERR_NVS_NO_FREE_PAGES || ret == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        ESP_ERROR_CHECK(nvs_flash_erase());
        ret = nvs_flash_init();
    }
    ESP_ERROR_CHECK(ret);

    uart_out_init();
#if !CONFIG_LINK_MODE_TB_SIM
    if (!csi_ring_init()) {
        ESP_LOGE(TAG, "CSI ring init failed");
        return;
    }
#endif

#if CONFIG_LINK_MODE_WIFI_MQTT || CONFIG_LINK_MODE_TB_SIM
    const bool connect_sta = true;
#else
    const bool connect_sta = false;
#endif

    wifi_setup_init(connect_sta);

#if CONFIG_LINK_MODE_TB_SIM
    wifi_setup_wait_for_sta_ip(15000);
    if (!tb_client_start()) {
        ESP_LOGE(TAG, "ThingsBoard client failed to start");
    }
    tb_sim_task_start();
    ESP_LOGI(TAG, "ready: mode=tb_sim tb=%s:%d ssid='%s'",
             CONFIG_TB_HOST, CONFIG_TB_PORT, CONFIG_WIFI_SSID);
    return;
#endif

    if (!csi_capture_init()) {
        return;
    }

    uint8_t actual_channel = 0;
    wifi_second_chan_t actual_second = WIFI_SECOND_CHAN_NONE;
    ESP_ERROR_CHECK(esp_wifi_get_channel(&actual_channel, &actual_second));
    ESP_LOGI(TAG, "post-init channel=%u second=%d", actual_channel, actual_second);

    room_profile_init();
    room_profile_maybe_start_boot_capture();

    infer_init();
    infer_task_start();

#if CONFIG_LINK_MODE_WIFI_MQTT
    wifi_setup_wait_for_sta_ip(15000);
    if (!tb_client_start()) {
        ESP_LOGE(TAG, "ThingsBoard client failed to start");
    } else {
        tb_client_subscribe_rpc(node_rpc_handler);
    }
#endif

    ESP_LOGI(TAG, "ready: mode=%s channel=%d uart_csv=%d",
             connect_sta ? "wifi+mqtt" : "uart", CONFIG_CSI_CHANNEL,
             CONFIG_UART_CSV_ENABLE);
}
