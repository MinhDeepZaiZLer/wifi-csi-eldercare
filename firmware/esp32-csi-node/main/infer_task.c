#include "infer_task.h"

#include <stdio.h>

#include "csi_features.h"
#include "csi_ring.h"
#include "esp_log.h"
#include "fall_gate.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "infer.h"
#include "room_profile.h"
#include "sdkconfig.h"
#include "tb_client.h"
#include "uart_out.h"

static const char *TAG = "infer_task";
static csi_window_t s_window;

static void infer_task(void *arg)
{
    (void)arg;

    csi_window_init(&s_window);

    fall_gate_t fall_gate;
    const fall_gate_config_t fall_cfg = {
        .confirm_samples = CONFIG_FALL_CONFIRM_SAMPLES,
        .rearm_samples = CONFIG_FALL_REARM_SAMPLES,
        .cooldown_us = (uint64_t)CONFIG_FALL_COOLDOWN_SECONDS * 1000000ULL,
    };
    fall_gate_init(&fall_gate, &fall_cfg);

    csi_pkt_t pkt;
    int64_t last_us = esp_timer_get_time();
    uint32_t total = 0;
    uint32_t dropped = 0;
    uint32_t last_received = 0;
    float last_rssi = 0.0f;
    uint16_t last_len = 0;
#if CONFIG_LINK_MODE_WIFI_MQTT
    int64_t last_publish_us = 0;
#endif

    while (1) {
        while (csi_ring_pop(&pkt, 0)) {
            room_profile_feed_packet(&pkt);
            csi_window_push(&s_window, &pkt);
            last_rssi = (float)pkt.rx_ctrl.rssi;
            last_len = pkt.len;
        }

        const int64_t now_us = esp_timer_get_time();
        const int64_t period_us = (int64_t)CONFIG_INFER_PERIOD_MS * 1000;
        if (now_us - last_us < period_us) {
            vTaskDelay(pdMS_TO_TICKS(10));
            continue;
        }

        csi_ring_stats(&total, &dropped);
        const uint32_t received = total + dropped;
        const float pps = (float)(received - last_received) * 1000000.0f / (float)(now_us - last_us);
        last_received = received;
        last_us = now_us;

        const float motion = csi_window_motion(&s_window);
        infer_result_t res = {
            .state = "warmup",
            .presence = motion > (float)CONFIG_WIFALL_MOTION_THRESHOLD_X10000 / 10000.0f,
            .fall = false,
            .fall_score = 0.0f,
            .motion = motion,
            .model_ok = false,
        };
        int64_t infer_start_us = 0;
        if (csi_window_ready(&s_window)) {
            infer_start_us = esp_timer_get_time();
            infer_run(&s_window, motion, &res);
        }
        const float infer_ms = infer_start_us
                                   ? (float)(esp_timer_get_time() - infer_start_us) / 1000.0f
                                   : 0.0f;

        const fall_gate_event_t fall_event = fall_gate_update(&fall_gate, now_us, res.fall);
        const bool fall_alert = fall_event == FALL_GATE_EVENT_CONFIRMED;

        const csi_features_t features = {
            .rssi = last_rssi,
            .pps = pps,
            .motion = res.motion,
            .presence = res.presence,
            .csi_len = last_len,
            .packets_total = total,
            .packets_dropped = dropped,
        };

        char scores_str[128] = {0};
        size_t scores_pos = 0;
        for (int i = 0; i < WIFALL_NUM_CLASSES; i++) {
            scores_pos += snprintf(scores_str + scores_pos, sizeof(scores_str) - scores_pos,
                                   "%s%.3f", i ? "," : "", res.scores[i]);
        }

        char line[512];
        snprintf(line, sizeof(line),
                 "INFER,{\"rssi\":%.1f,\"pps\":%.1f,\"motion\":%.4f,\"presence\":%d,"
                 "\"state\":\"%s\",\"fall\":%d,\"fall_alert\":%d,"
                 "\"fall_gate\":\"%s\",\"score\":%.4f,\"model_ok\":%d,"
                 "\"infer_ms\":%.1f,\"scores\":[%s],"
                 "\"csi_len\":%u,\"total\":%lu,\"dropped\":%lu}",
                 features.rssi, features.pps, features.motion,
                 features.presence ? 1 : 0, res.state ? res.state : "unknown",
                  res.fall ? 1 : 0, fall_alert ? 1 : 0,
                  fall_gate_state_name(&fall_gate), res.fall_score, res.model_ok ? 1 : 0,
                  infer_ms, scores_str,
                  (unsigned)features.csi_len, (unsigned long)features.packets_total,
                 (unsigned long)features.packets_dropped);
        uart_line_emit(line);

#if CONFIG_LINK_MODE_WIFI_MQTT
        if (fall_alert) {
            ESP_LOGW(TAG, "fall confirmed: score=%.3f motion=%.4f", res.fall_score, res.motion);
            tb_client_publish_fall(&res);
        }

        if (last_publish_us == 0 ||
            now_us - last_publish_us >= (int64_t)CONFIG_TB_PUBLISH_INTERVAL_S * 1000000) {
            tb_client_publish_telemetry(&features, &res);
            last_publish_us = now_us;
        }
#endif
    }
}

void infer_task_start(void)
{
    BaseType_t ok = xTaskCreatePinnedToCore(infer_task, "infer", 10240, NULL, 5, NULL, 1);
    if (ok != pdPASS) {
        ESP_LOGE(TAG, "failed to create inference task");
    }
}
