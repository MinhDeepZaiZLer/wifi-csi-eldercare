#include <string.h>

#include "csi_ring.h"
#include "csi_types.h"
#include "esp_csi_gain_ctrl.h"
#include "esp_event.h"
#include "esp_log.h"
#include "esp_mac.h"
#include "esp_netif.h"
#include "esp_now.h"
#include "esp_wifi.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "infer.h"
#include "infer_task.h"
#include "nvs_flash.h"
#include "sdkconfig.h"
#include "tb_client.h"
#include "tb_sim_task.h"
#include "uart_out.h"

#ifndef CONFIG_UART_CSV_ENABLE
#define CONFIG_UART_CSV_ENABLE 0
#endif

static const char *TAG = "csi-node";
static const uint8_t SENDER_MAC[6] = {0x1a, 0x00, 0x00, 0x00, 0x00, 0x00};

#if CONFIG_IDF_TARGET_ESP32S3 || CONFIG_IDF_TARGET_ESP32C3 || \
    CONFIG_IDF_TARGET_ESP32C5 || CONFIG_IDF_TARGET_ESP32C6 || CONFIG_IDF_TARGET_ESP32C61
#define GAIN_CONTROL 1
#else
#define GAIN_CONTROL 0
#endif

static void wifi_event_handler(void *arg, esp_event_base_t base, int32_t id, void *data)
{
    (void)arg;
    (void)data;
    if (base == WIFI_EVENT && id == WIFI_EVENT_STA_DISCONNECTED) {
        ESP_LOGW(TAG, "WiFi disconnected; reconnecting");
        esp_wifi_connect();
    }
}

static void esp_now_recv_cb(const esp_now_recv_info_t *info, const uint8_t *data, int data_len)
{
    static int logged;
    if (logged < 10 && info && info->src_addr) {
        ESP_LOGI(TAG, "ESPNOW recv mac=" MACSTR " len=%d", MAC2STR(info->src_addr), data_len);
        logged++;
    }
}

static bool wait_for_sta_ip(uint32_t timeout_ms)
{
    esp_netif_t *netif = esp_netif_get_handle_from_ifkey("WIFI_STA_DEF");
    if (!netif) {
        ESP_LOGE(TAG, "STA netif not found");
        return false;
    }
    const TickType_t deadline = xTaskGetTickCount() + pdMS_TO_TICKS(timeout_ms);
    while (xTaskGetTickCount() < deadline) {
        esp_netif_ip_info_t ip;
        if (esp_netif_get_ip_info(netif, &ip) == ESP_OK && ip.ip.addr != 0) {
            ESP_LOGI(TAG, "STA got IP 0x%08x", (unsigned)ip.ip.addr);
            return true;
        }
        vTaskDelay(pdMS_TO_TICKS(200));
    }
    ESP_LOGW(TAG, "no IP after %u ms; MQTT will still retry", (unsigned)timeout_ms);
    return false;
}

static void wifi_init(bool connect_sta)
{
    ESP_ERROR_CHECK(esp_event_loop_create_default());
    ESP_ERROR_CHECK(esp_netif_init());

    if (connect_sta) {
        esp_netif_create_default_wifi_sta();
    }

    wifi_init_config_t cfg = WIFI_INIT_CONFIG_DEFAULT();
    ESP_ERROR_CHECK(esp_wifi_init(&cfg));
    ESP_ERROR_CHECK(esp_wifi_set_mode(WIFI_MODE_STA));
    ESP_ERROR_CHECK(esp_wifi_set_storage(WIFI_STORAGE_RAM));
    ESP_ERROR_CHECK(esp_wifi_set_bandwidth(WIFI_IF_STA, WIFI_BW_HT20));

    if (connect_sta) {
        ESP_ERROR_CHECK(esp_event_handler_instance_register(WIFI_EVENT, ESP_EVENT_ANY_ID,
                                                            &wifi_event_handler, NULL, NULL));
        wifi_config_t wc = {0};
        strncpy((char *)wc.sta.ssid, CONFIG_WIFI_SSID, sizeof(wc.sta.ssid) - 1);
        strncpy((char *)wc.sta.password, CONFIG_WIFI_PASSWORD, sizeof(wc.sta.password) - 1);
        wc.sta.threshold.authmode = WIFI_AUTH_OPEN;
        ESP_ERROR_CHECK(esp_wifi_set_config(WIFI_IF_STA, &wc));
    }

    ESP_ERROR_CHECK(esp_wifi_start());
    ESP_ERROR_CHECK(esp_wifi_set_ps(WIFI_PS_NONE));

    if (connect_sta) {
        ESP_LOGI(TAG, "connecting to SSID '%s'", CONFIG_WIFI_SSID);
        esp_wifi_connect();
    } else {
        ESP_ERROR_CHECK(esp_wifi_set_channel(CONFIG_CSI_CHANNEL, WIFI_SECOND_CHAN_NONE));
        ESP_LOGI(TAG, "UART mode on channel %d HT20", CONFIG_CSI_CHANNEL);
    }
}

static void esp_now_link_init(void)
{
    ESP_ERROR_CHECK(esp_now_init());
    ESP_ERROR_CHECK(esp_now_set_pmk((uint8_t *)"pmk1234567890123"));
    ESP_ERROR_CHECK(esp_now_register_recv_cb(esp_now_recv_cb));

    esp_now_peer_info_t peer = {
        .channel = CONFIG_CSI_CHANNEL,
        .ifidx = WIFI_IF_STA,
        .encrypt = false,
        .peer_addr = {0xff, 0xff, 0xff, 0xff, 0xff, 0xff},
    };
    esp_err_t err = esp_now_add_peer(&peer);
    if (err != ESP_OK && err != ESP_ERR_ESPNOW_EXIST) {
        ESP_ERROR_CHECK(err);
    }

    esp_now_peer_info_t sender_peer = {
        .channel = CONFIG_CSI_CHANNEL,
        .ifidx = WIFI_IF_STA,
        .encrypt = false,
        .peer_addr = {0x1a, 0x00, 0x00, 0x00, 0x00, 0x00},
    };
    err = esp_now_add_peer(&sender_peer);
    if (err != ESP_OK && err != ESP_ERR_ESPNOW_EXIST) {
        ESP_ERROR_CHECK(err);
    }

    esp_now_rate_config_t rate = {
        .phymode = WIFI_PHY_MODE_HT20,
        .rate = WIFI_PHY_RATE_MCS0_LGI,
        .ersu = false,
        .dcm = false,
    };
    ESP_ERROR_CHECK(esp_now_set_peer_rate_config(peer.peer_addr, &rate));
}

static void csi_rx_cb(void *ctx, wifi_csi_info_t *info)
{
    (void)ctx;

    static int raw_dbg;
    if (raw_dbg < 30) {
        if (info) {
            ESP_LOGI(TAG, "CSI CB mac=" MACSTR " len=%d buf=%p first=%d",
                     MAC2STR(info->mac), info->len, info->buf, info->first_word_invalid);
        } else {
            ESP_LOGI(TAG, "CSI CB info=NULL");
        }
        raw_dbg++;
    }

    if (!info || !info->buf || info->len == 0 || info->len > CSI_MAX_LEN || (info->len % 2)) {
        return;
    }

    static int dbg_count;
    if (dbg_count < 100) {
        ESP_LOGI(TAG, "CSI rx mac=" MACSTR " len=%d", MAC2STR(info->mac), info->len);
        dbg_count++;
    }

    if (memcmp(info->mac, SENDER_MAC, sizeof(SENDER_MAC)) != 0) {
        return;
    }

    static int sender_dbg;
    if (sender_dbg < 5) {
        ESP_LOGI(TAG, "CSI rx SENDER mac=" MACSTR " len=%d", MAC2STR(info->mac), info->len);
        sender_dbg++;
    }

    static int s_count;
    float gain_compensation = 1.0f;

#if GAIN_CONTROL
    static uint8_t agc_gain;
    static int8_t fft_gain;
    static uint8_t agc_baseline;
    static int8_t fft_baseline;
    esp_csi_gain_ctrl_get_rx_gain(&info->rx_ctrl, &agc_gain, &fft_gain);
    if (s_count < 100) {
        esp_csi_gain_ctrl_record_rx_gain(agc_gain, fft_gain);
    } else if (s_count == 100) {
        esp_csi_gain_ctrl_get_rx_gain_baseline(&agc_baseline, &fft_baseline);
        ESP_LOGI(TAG, "gain baseline agc=%u fft=%d", agc_baseline, fft_baseline);
    }
    esp_csi_gain_ctrl_get_gain_compensation(&gain_compensation, agc_gain, fft_gain);
#endif
    (void)gain_compensation;

    csi_pkt_t pkt = {0};
    pkt.rx_ctrl = info->rx_ctrl;
    memcpy(pkt.mac, info->mac, sizeof(pkt.mac));
    pkt.len = info->len;
    pkt.first_word_invalid = info->first_word_invalid;
    pkt.gain = 1.0f;
    if (info->payload) {
        memcpy(&pkt.seq, info->payload + 15, sizeof(pkt.seq));
    }
    memcpy(pkt.buf, info->buf, info->len);

    if (!csi_ring_push(&pkt) && (s_count % 100) == 0) {
        ESP_LOGW(TAG, "CSI ring full; dropping packet");
    }

#if CONFIG_UART_CSV_ENABLE
    uart_csv_emit(&pkt);
#endif

    s_count++;
}

static void promiscuous_cb(void *buf, wifi_promiscuous_pkt_type_t type)
{
    static int logged;
    if (logged < 20 && buf) {
        const wifi_promiscuous_pkt_t *pkt = (const wifi_promiscuous_pkt_t *)buf;
        const uint8_t *src = pkt->payload + 10;
        ESP_LOGI(TAG, "PROMISC type=%d len=%d src=" MACSTR,
                 (int)type, (int)pkt->rx_ctrl.sig_len, MAC2STR(src));
        logged++;
    }
}

static void csi_init(void)
{
    ESP_ERROR_CHECK(esp_wifi_set_ps(WIFI_PS_NONE));
    ESP_ERROR_CHECK(esp_wifi_set_promiscuous(true));
    ESP_ERROR_CHECK(esp_wifi_set_promiscuous_rx_cb(promiscuous_cb));

    wifi_promiscuous_filter_t filter = {.filter_mask = WIFI_PROMIS_FILTER_MASK_ALL};
    ESP_ERROR_CHECK(esp_wifi_set_promiscuous_filter(&filter));

    wifi_csi_config_t csi_config = {
        .lltf_en = true,
        .htltf_en = false,
        .stbc_htltf2_en = false,
        .ltf_merge_en = false,
        .channel_filter_en = false,
        .manu_scale = false,
        .shift = false,
    };
    ESP_ERROR_CHECK(esp_wifi_set_csi_config(&csi_config));
    ESP_ERROR_CHECK(esp_wifi_set_csi_rx_cb(csi_rx_cb, NULL));
    ESP_ERROR_CHECK(esp_wifi_set_csi(true));
}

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

    wifi_init(connect_sta);

#if CONFIG_LINK_MODE_TB_SIM
    wait_for_sta_ip(15000);
    if (!tb_client_start()) {
        ESP_LOGE(TAG, "ThingsBoard client failed to start");
    }
    tb_sim_task_start();
    ESP_LOGI(TAG, "ready: mode=tb_sim tb=%s:%d ssid='%s'",
             CONFIG_TB_HOST, CONFIG_TB_PORT, CONFIG_WIFI_SSID);
    return;
#endif

    csi_init();

    uint8_t actual_channel = 0;
    wifi_second_chan_t actual_second = WIFI_SECOND_CHAN_NONE;
    ESP_ERROR_CHECK(esp_wifi_get_channel(&actual_channel, &actual_second));
    ESP_LOGI(TAG, "post-init channel=%u second=%d", actual_channel, actual_second);

    infer_init();
    infer_task_start();

#if CONFIG_LINK_MODE_WIFI_MQTT
    wait_for_sta_ip(15000);
    if (!tb_client_start()) {
        ESP_LOGE(TAG, "ThingsBoard client failed to start");
    }
#endif

    ESP_LOGI(TAG, "ready: mode=%s channel=%d uart_csv=%d",
             connect_sta ? "wifi+mqtt" : "uart", CONFIG_CSI_CHANNEL,
             CONFIG_UART_CSV_ENABLE);
}
