#include "tb_client.h"

#include <stdio.h>
#include <string.h>

#include "cJSON.h"
#include "esp_crt_bundle.h"
#include "esp_log.h"
#include "mqtt_client.h"
#include "sdkconfig.h"

static const char *TAG = "tb_client";

static void copy_str(char *dst, size_t dst_size, const char *src)
{
    if (!dst || dst_size == 0) {
        return;
    }
    if (!src) {
        dst[0] = '\0';
        return;
    }
    size_t n = strlen(src);
    if (n >= dst_size) {
        n = dst_size - 1;
    }
    memcpy(dst, src, n);
    dst[n] = '\0';
}

#define TB_RX_MAX 1024
#define TB_TOPIC_MAX 160

static esp_mqtt_client_handle_t s_client;
static volatile bool s_connected;
static tb_rpc_handler_t g_rpc_handler = NULL;
static char g_last_request_id[64] = {0};
static char s_rx_topic[TB_TOPIC_MAX];
static char s_rx_buf[TB_RX_MAX];
static size_t s_rx_len;
static char s_rpc_params[TB_RX_MAX];

static bool publish_json(const char *topic, const char *json, int retain)
{
    if (!s_client || !s_connected || !json) {
        return false;
    }
    return esp_mqtt_client_publish(s_client, topic, json, 0, 1, retain) >= 0;
}

static void mqtt_event_handler(void *args, esp_event_base_t base, int32_t event_id, void *event_data)
{
    (void)args;
    (void)base;
    (void)event_data;

    switch (event_id) {
    case MQTT_EVENT_CONNECTED: {
        s_connected = true;
        ESP_LOGI(TAG, "MQTT connected");
        char attrs[160];
        snprintf(attrs, sizeof(attrs), "{\"fw\":\"%s\",\"room\":\"%s\",\"subject\":\"%s\"}",
                 CSI_TB_VERSION, CONFIG_TB_ROOM, CONFIG_TB_SUBJECT);
        esp_mqtt_client_publish(s_client, "v1/devices/me/attributes", attrs, 0, 1, 1);
        if (g_rpc_handler) {
            esp_mqtt_client_subscribe(s_client, "v1/devices/me/rpc/request/+", 1);
        }
        break;
    }
    case MQTT_EVENT_DISCONNECTED:
        s_connected = false;
        ESP_LOGW(TAG, "MQTT disconnected");
        break;
    case MQTT_EVENT_ERROR:
        s_connected = false;
        ESP_LOGE(TAG, "MQTT error");
        break;
    case MQTT_EVENT_DATA: {
        esp_mqtt_event_t *d = event_data;
        if (d->current_data_offset == 0) {
            size_t tlen = d->topic_len < sizeof(s_rx_topic) - 1
                              ? (size_t)d->topic_len
                              : sizeof(s_rx_topic) - 1;
            if (d->topic && tlen > 0) {
                memcpy(s_rx_topic, d->topic, tlen);
            }
            s_rx_topic[tlen] = '\0';
            s_rx_len = 0;
        }
        int total_len = d->total_data_len > 0 ? d->total_data_len : d->data_len;
        if (s_rx_len + (size_t)d->data_len >= TB_RX_MAX) {
            ESP_LOGW(TAG, "incoming MQTT message too large (%d bytes)", total_len);
            s_rx_len = 0;
            break;
        }
        if (d->data && d->data_len > 0) {
            memcpy(s_rx_buf + s_rx_len, d->data, d->data_len);
            s_rx_len += (size_t)d->data_len;
            s_rx_buf[s_rx_len] = '\0';
        }
        if ((int)s_rx_len < total_len) {
            break;
        }

        if (strncmp(s_rx_topic, "v1/devices/me/rpc/request/", 26) != 0) {
            s_rx_len = 0;
            break;
        }
        const char *rest = s_rx_topic + 26;
        char request_id[64] = {0};
        char method[64] = {0};
        const char *slash = strchr(rest, '/');
        if (slash) {
            size_t n = (size_t)(slash - rest);
            if (n >= sizeof(request_id)) n = sizeof(request_id) - 1;
            memcpy(request_id, rest, n);
        } else {
            copy_str(request_id, sizeof(request_id), rest);
        }

        s_rpc_params[0] = '\0';
        cJSON *obj = cJSON_ParseWithLength(s_rx_buf, s_rx_len);
        if (obj) {
            cJSON *m = cJSON_GetObjectItem(obj, "method");
            if (m && m->valuestring) {
                copy_str(method, sizeof(method), m->valuestring);
            }
            cJSON *p = cJSON_GetObjectItem(obj, "params");
            if (p) {
                char *ps = cJSON_PrintUnformatted(p);
                if (ps) {
                    copy_str(s_rpc_params, sizeof(s_rpc_params), ps);
                    cJSON_free(ps);
                }
            }
            cJSON_Delete(obj);
        }

        char resp[384] = {0};
        if (g_rpc_handler) {
            g_rpc_handler(method, s_rpc_params, resp, sizeof(resp));
        }
        copy_str(g_last_request_id, sizeof(g_last_request_id), request_id);
        if (request_id[0]) {
            tb_client_publish_rpc_response(request_id, true, resp);
        }
        s_rx_len = 0;
        break;
    }
    default:
        break;
    }
}

bool tb_client_start(void)
{
    if (strlen(CONFIG_TB_TOKEN) == 0) {
        ESP_LOGE(TAG, "CONFIG_TB_TOKEN is empty; set it with menuconfig");
        return false;
    }

    static char uri[160];
#if CONFIG_TB_TLS
    snprintf(uri, sizeof(uri), "mqtts://%s:%d", CONFIG_TB_HOST, CONFIG_TB_PORT);
#else
    snprintf(uri, sizeof(uri), "mqtt://%s:%d", CONFIG_TB_HOST, CONFIG_TB_PORT);
#endif

    esp_mqtt_client_config_t cfg = {0};
    cfg.broker.address.uri = uri;
    cfg.credentials.username = CONFIG_TB_TOKEN;
    cfg.credentials.authentication.password = "";
    cfg.session.keepalive = 60;
    cfg.network.reconnect_timeout_ms = 5000;
    cfg.buffer.size = 2048;
#if CONFIG_TB_TLS
    cfg.broker.verification.crt_bundle_attach = esp_crt_bundle_attach;
#endif

    s_client = esp_mqtt_client_init(&cfg);
    if (!s_client) {
        ESP_LOGE(TAG, "esp_mqtt_client_init failed");
        return false;
    }

    esp_mqtt_client_register_event(s_client, ESP_EVENT_ANY_ID, mqtt_event_handler, NULL);
    esp_err_t err = esp_mqtt_client_start(s_client);
    if (err != ESP_OK) {
        ESP_LOGE(TAG, "esp_mqtt_client_start failed: %s", esp_err_to_name(err));
        return false;
    }

    ESP_LOGI(TAG, "connecting to %s", uri);
    return true;
}

bool tb_client_is_connected(void)
{
    return s_connected;
}

void tb_client_publish_telemetry(const csi_features_t *f, const infer_result_t *r)
{
    if (!f || !r) {
        return;
    }

    cJSON *root = cJSON_CreateObject();
    if (!root) {
        return;
    }

    cJSON_AddNumberToObject(root, "rssi", f->rssi);
    cJSON_AddNumberToObject(root, "pps", f->pps);
    cJSON_AddNumberToObject(root, "motion", f->motion);
    cJSON_AddNumberToObject(root, "presence", f->presence ? 1 : 0);
    cJSON_AddStringToObject(root, "state", r->state ? r->state : "unknown");
    cJSON_AddNumberToObject(root, "csi_len", f->csi_len);

    char *json = cJSON_PrintUnformatted(root);
    if (json) {
        publish_json("v1/devices/me/telemetry", json, 0);
        cJSON_free(json);
    }
    cJSON_Delete(root);
}

void tb_client_publish_fall(const infer_result_t *r)
{
    if (!r) {
        return;
    }

    cJSON *root = cJSON_CreateObject();
    if (!root) {
        return;
    }

    cJSON_AddStringToObject(root, "event", "fall");
    cJSON_AddNumberToObject(root, "score", r->fall_score);
    cJSON_AddStringToObject(root, "state", r->state ? r->state : "fall");
    cJSON_AddNumberToObject(root, "motion", r->motion);

    char *json = cJSON_PrintUnformatted(root);
    if (json) {
        publish_json("v1/devices/me/telemetry", json, 1);
        cJSON_free(json);
    }
    cJSON_Delete(root);
}

bool tb_client_subscribe_rpc(tb_rpc_handler_t handler)
{
    g_rpc_handler = handler;
    if (s_client && s_connected) {
        return esp_mqtt_client_subscribe(s_client, "v1/devices/me/rpc/request/+", 1) >= 0;
    }
    return true;
}

bool tb_client_publish_rpc_response(const char *request_id, bool success, const char *json)
{
    if (!s_client || !s_connected || !request_id) {
        return false;
    }
    char topic[128];
    snprintf(topic, sizeof(topic), "v1/devices/me/rpc/response/%s", request_id);
    const char *body = json ? json : (success ? "{\"ok\":true}" : "{\"ok\":false}");
    return esp_mqtt_client_publish(s_client, topic, body, 0, 1, 0) >= 0;
}

bool tb_client_publish_telemetry_json(const char *json)
{
    if (!json) {
        return false;
    }
    return publish_json("v1/devices/me/telemetry", json, 0);
}
