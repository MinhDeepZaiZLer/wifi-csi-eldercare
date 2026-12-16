#include "tb_sim_task.h"

#include <stdio.h>

#include "esp_log.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "sdkconfig.h"
#include "tb_client.h"
#include "uart_out.h"

static const char *TAG = "tb_sim";

typedef struct {
    const char *state;
    bool presence;
    float motion;
    bool fall;
    float fall_score;
    float rssi;
    float pps;
} sim_step_t;

/*
 * Simulated output of the 5-class AI model (FA/GU/LD/SD/WA mapped to the
 * product states fall/get_up/lie/sit/walk). Values are chosen to look like a
 * real inference stream so the ThingsBoard device/backend can be wired up
 * before the TFLite model is integrated.
 */
static const sim_step_t s_scenario[] = {
    {"walk",   true,  0.048f, false, 0.00f, -48.0f, 50.0f},
    {"sit",    true,  0.012f, false, 0.00f, -50.0f, 49.0f},
    {"lie",    true,  0.008f, false, 0.00f, -52.0f, 48.0f},
    {"get_up", true,  0.061f, false, 0.00f, -47.0f, 51.0f},
    {"walk",   true,  0.044f, false, 0.00f, -49.0f, 50.0f},
    {"fall",   true,  0.412f, true,  0.93f, -44.0f, 53.0f},
    {"walk",   true,  0.039f, false, 0.00f, -49.0f, 50.0f},
    {"empty",  false, 0.004f, false, 0.00f, -55.0f, 47.0f},
};

static void tb_sim_task(void *arg)
{
    (void)arg;

    const size_t steps = sizeof(s_scenario) / sizeof(s_scenario[0]);
    const TickType_t interval = pdMS_TO_TICKS((uint32_t)CONFIG_TB_PUBLISH_INTERVAL_S * 1000U);
    size_t step = 0;
    bool previous_fall = false;

    while (1) {
        if (!tb_client_is_connected()) {
            ESP_LOGW(TAG, "waiting for ThingsBoard connection...");
            vTaskDelay(pdMS_TO_TICKS(2000));
            continue;
        }

        const sim_step_t *s = &s_scenario[step];
        const csi_features_t features = {
            .rssi = s->rssi,
            .pps = s->pps,
            .motion = s->motion,
            .presence = s->presence,
            .csi_len = 128,
            .packets_total = 0,
            .packets_dropped = 0,
        };
        const infer_result_t res = {
            .state = s->state,
            .presence = s->presence,
            .fall = s->fall,
            .fall_score = s->fall_score,
            .motion = s->motion,
            .model_ok = true,
        };

        char line[192];
        snprintf(line, sizeof(line),
                 "INFER,{\"rssi\":%.1f,\"pps\":%.1f,\"motion\":%.4f,\"presence\":%d,"
                 "\"state\":\"%s\",\"fall\":%d,\"score\":%.4f,\"model_ok\":1,"
                 "\"csi_len\":128,\"total\":0,\"dropped\":0}",
                 features.rssi, features.pps, features.motion,
                 features.presence ? 1 : 0, res.state,
                 res.fall ? 1 : 0, res.fall_score);
        uart_line_emit(line);

        if (res.fall && !previous_fall) {
            tb_client_publish_fall(&res);
        }
        previous_fall = res.fall;

        tb_client_publish_telemetry(&features, &res);
        ESP_LOGI(TAG, "sim %u/%u: state=%s fall=%d",
                 (unsigned)(step + 1), (unsigned)steps, res.state, res.fall ? 1 : 0);

        step = (step + 1) % steps;
        vTaskDelay(interval);
    }
}

void tb_sim_task_start(void)
{
    BaseType_t ok = xTaskCreatePinnedToCore(tb_sim_task, "tb_sim", 4096, NULL, 5, NULL, 1);
    if (ok != pdPASS) {
        ESP_LOGE(TAG, "failed to create TB simulator task");
    }
}
